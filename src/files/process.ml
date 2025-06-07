let log = Config.sub_log "photocaml.process"

open Model
open Lwt.Syntax

let pp_command (fmt : Format.formatter) (name, args) =
  Format.fprintf fmt "%s %a" name
    (Format.array ~sep:(Format.return " ") Format.string)
    args

let run_with_log cmd =
  let+ exit_status = Lwt_process.exec cmd in
  match exit_status with
  | WEXITED 0 -> ()
  | WEXITED i ->
      log.error (fun log ->
          log "Command %a exited wity status %i" pp_command cmd i)
  | WSIGNALED i | WSTOPPED i ->
      log.error (fun log ->
          log "Command %a was killed or stopped by signal %i" pp_command cmd i)

(* todo use Filename.quote command *)
let identity_command source =
  ("", [| "exiftool"; "-csv"; Fpath.to_string source |])

let vips_autorot ~quality ~source ~dest =
  let dest =
    Format.sprintf
      "%a[Q=%i,interlace,optimize-coding,trellis-quant,optimize-scans,quant-table=2]"
      Fpath.pp dest quality
  in
  ("", [| "vips"; "autorot"; Fpath.to_string source; dest |])

let vips_resize ~size ~source ~dest =
  let dest =
    let open Fpath in
    Format.sprintf "%a[Q=65,optimize_coding,strip]" Fpath.pp (cwd () // dest)
  in
  ( "",
    [|
      "vipsthumbnail";
      Fpath.to_string source;
      "-o";
      dest;
      "--size";
      string_of_int size;
    |] )

let vips_dzsave ~source ~dir name =
  let dest = Fpath.(dir / name) in
  let source = Format.sprintf "%a[autorotate]" Fpath.pp source in
  ( "",
    [|
      "vips";
      "dzsave";
      source;
      Fpath.to_string dest;
      "--tile-size=256";
      "--overlap=0";
      "--centre=true";
      "--strip=true";
      "--suffix=.jpg[Q=85]";
    |] )

let backup_db_sqlite3 file =
  let path = Fpath.to_string file in
  let query = Format.sprintf ".backup '%s.bak'" path in
  let cmd = ("", [| "sqlite3"; path; query |]) in
  run_with_log cmd

let () = Db.backup_db_sqlite3_forward := backup_db_sqlite3
let get_metadata image = Lwt_process.pread @@ identity_command image

let get_metadata source =
  let+ meta = get_metadata source in
  Metadata.parse meta

let original ?(full = false) ~config (image : Image.t) =
  match Fpath.to_string image.source.path with
  | "/dummy" ->
      let dir = Paths.Managed.item ~config image.owner ~item_uuid:image.uuid in
      let+ () =
        match
          Hashtbl.find_opt Process_queue.current (Initial_processing image.id)
        with
        | None -> Lwt.return_unit
        | Some waiter -> waiter
      in
      if full then Fpath.(dir / "full.jpeg") else Fpath.(dir / "original.jpeg")
      (* TODO: wait for original*)
  | _ -> Lwt.return image.source.path

let make_thumb ~(config : Config.t) (image : Image.t) =
  Cache.try_
    ~cache_path:(Cache.thumbnail_for ~config)
    image
    ~make:(fun dest ->
      let size = config.thumb_max_size in
      let* source = original ~config image in
      run_with_log @@ vips_resize ~size ~source ~dest)
    ~read:(fun _ -> Lwt.return ())

let make_full ~(config : Config.t) (image : Image.t) =
  Cache.try_ ~cache_path:(Cache.full_for ~config) image
    ~make:(fun dest ->
      let* source = original ~full:true ~config image in
      Lwt_unix.link (Fpath.to_string source) (Fpath.to_string dest))
    ~read:(fun _ -> Lwt.return ())

let make_tiles ~(config : Config.t) (image : Image.t) =
  Cache.try_ ~cache_path:(Cache.tiles_for ~config) image
    ~make:(fun _dest ->
      let dir = Cache.folder_for ~config image in
      let* source = original ~config image in
      run_with_log @@ vips_dzsave ~source ~dir image.source.name)
    ~read:(fun _ -> Lwt.return ())

let image_cache ~(config : Config.t) ~components image =
  let cache_folder = Cache.folder_for ~config image in
  if not @@ Sys.file_exists @@ Fpath.to_string cache_folder then (
    log.debug (fun log -> log "Make cache folder %a" Fpath.pp cache_folder);
    Utils.Path.mkdir_multi
      ~path:(Fpath.to_string cache_folder)
      Config.cache_dir_permissions);
  Lwt_list.iter_p
    (function
      | Cache.Thumbnail -> make_thumb ~config image
      | Full -> make_full ~config image
      | Tiles -> make_tiles ~config image)
    components

let source db ~(config : Config.t) ?(cache = [ Cache.Thumbnail ]) source =
  (* Does this image already have a uuid ? *)
  let open Lwt_result.Syntax in
  let* image = Image.make config db ~get_metadata source in
  let+ () = Lwt_result.ok @@ image_cache ~config ~components:cache image in
  Lwt.return image

(** When a file is uploaded we perform two ressource intensive tasks:

    1. We make a re-encoded copy of the image and delete the original.

    2. We create a large, high quality (with linear light) resize of the
    original. This version of the image is the one shown before zooming in the
    gallery.

    These are slow (more than 5 seconds for large images), so we cannot rely on
    on-the-fly generation and caching.

    Once the user starts zooming we serve the tiled version of the original.

    TODO: hopefully these tiles can be generated on-the-fly.

    TODO: prepare the tiled version when a full-size image is requested. *)

let vips_fine_resize ~size ~source ~dest =
  let dest =
    let open Fpath in
    Format.sprintf
      "%a[Q=75,interlace,optimize-coding,trellis-quant,optimize-scans,quant-table=2,strip]"
      Fpath.pp
      (cwd () // dest)
  in
  ( "",
    [|
      "vipsthumbnail";
      Fpath.to_string source;
      "-o";
      dest;
      "--size";
      string_of_int size;
      "--linear";
    |] )

let reencode_image ~(config : Config.t) source dest =
  ignore config;
  let* quality =
    let command =
      Lwt_process.shell
        (Format.sprintf "magick identify -format '%%Q' %S"
           (Fpath.to_string source))
    in
    Lwt_process.pread command
  in
  let quality = int_of_string_opt quality |> Option.value ~default:90 in
  run_with_log @@ vips_autorot ~quality ~source ~dest

(* [on_upload] returns the updates image with metadata and source information
for updating the database. *)
let on_upload ~config temp_file dest_dir (db_placeholder : Model.Image.t) =
  let reencoded_original = Fpath.(dest_dir / "original.jpeg") in
  let* () = Utils.Path.mkdirs ~perm:0o700 dest_dir in
  let* () = reencode_image ~config temp_file reencoded_original in
  let* () = Lwt_unix.unlink (Fpath.to_string temp_file) in
  let* () =
    let size = config.full_image_max_size in
    let source = reencoded_original in
    let dest = Fpath.(dest_dir / "full.jpeg") in
    run_with_log @@ vips_fine_resize ~size ~source ~dest
  in
  let* metadata = get_metadata reencoded_original in
  let+ { st_ctime; st_mtime; st_size; _ } =
    Lwt_unix.stat (Fpath.to_string reencoded_original)
  in
  {
    db_placeholder with
    metadata;
    source = { db_placeholder.source with st_ctime; st_mtime; st_size };
  }
