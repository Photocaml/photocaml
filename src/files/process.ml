let log = Config.sub_log "photocaml.process"

open Model
open Lwt.Syntax

let pp_command (fmt : Format.formatter) (name, args) =
  Format.fprintf fmt "%s %a" name
    (Format.array ~sep:(Format.return " ") Format.string)
    args

let run_with_log cmd =
  let stderr_r, stderr_w = Lwt_unix.pipe_in ~cloexec:true () in
  let* exit_status =
    Lwt_process.exec ~stdout:`Dev_null ~stderr:(`FD_move stderr_w) cmd
  in
  let+ stderr = Lwt_io.(read (of_fd ~mode:Input stderr_r)) in
  match exit_status with
  | WEXITED 0 ->
      log.debug (fun log ->
          log "Command %a successful.\nstderr: %s" pp_command cmd stderr)
  | WEXITED i ->
      log.error (fun log ->
          log "Command %a exited with status %i.\n%s" pp_command cmd i stderr)
  | WSIGNALED i | WSTOPPED i ->
      log.error (fun log ->
          log "Command %a was killed or stopped by signal %i" pp_command cmd i)

(* todo use Filename.quote command *)
let identity_command source =
  ("", [| "exiftool"; "-csv"; Fpath.to_string source |])

let vips_autorot ~quality ~source ~dest =
  let dest =
    Format.sprintf
      "%a[Q=%i,optimize-coding,trellis-quant,quant-table=2,keep=exif:xmp:iptc:icc]"
      Fpath.pp dest quality
  in
  ("", [| "vips"; "autorot"; Fpath.to_string source; dest |])

let vips_resize ~size ~source ~dest =
  let dest =
    let open Fpath in
    Format.sprintf "%a[Q=65,interlace,optimize-scans,optimize_coding,strip]"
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
      "--tile-size=254";
      "--overlap=1";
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
      "%a[Q=75,interlace,optimize-scans,optimize-coding,trellis-quant,quant-table=2,strip]"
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

let mk_parent_dir_path dest = Utils.Path.mkdirs ~perm:0o700 (Fpath.parent dest)

let mk_thumb ~size ~source ~dest =
  let* () = mk_parent_dir_path dest in
  run_with_log @@ vips_resize ~size ~source ~dest

let mk_full ~size ~source ~dest =
  let* () = mk_parent_dir_path dest in
  run_with_log @@ vips_fine_resize ~size ~source ~dest

let mk_tiles ~source ~dir =
  let* () = mk_parent_dir_path dir in
  run_with_log @@ vips_dzsave ~source ~dir ""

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
let on_upload ~config temp_file (db_placeholder : Model.Image.t) =
  let original_file_path =
    Paths.path_of_variant ~config db_placeholder Source
  in
  let* () = mk_parent_dir_path original_file_path in
  let* () =
    (* Local users are trusted, we keep the original file *)
    if Image.is_local db_placeholder then
      Lwt_io.with_file ~mode:Input (Fpath.to_string temp_file) @@ fun input ->
      Lwt_io.with_file ~mode:Output (Fpath.to_string original_file_path)
      @@ fun output -> Lwt_io.read_chars input |> Lwt_io.write_chars output
    else
      (* Otherwise we reencode it. TODO more security measures should be taken
         here:
          - Sandbox vips processes
          - Virus scan ?
          - Metadata filter *)
      reencode_image ~config temp_file original_file_path
  in
  let* () = Lwt_unix.unlink (Fpath.to_string temp_file) in
  let* () =
    let size = config.full_image_max_size in
    let source = original_file_path in
    let dest = Paths.path_of_variant ~config db_placeholder Full in
    let* () = mk_parent_dir_path dest in
    run_with_log @@ vips_fine_resize ~size ~source ~dest
  in
  let* metadata = get_metadata original_file_path in
  log.debug (fun l ->
      l "Image %S has size %ix%i" db_placeholder.source.filename metadata.width
        metadata.height);
  let+ { st_ctime; st_mtime; st_size; _ } =
    Lwt_unix.stat (Fpath.to_string original_file_path)
  in
  {
    db_placeholder with
    metadata;
    source = { db_placeholder.source with st_ctime; st_mtime; st_size };
  }

let on_scan ~(config : Config.t) ~dest_dir ~cache (img : Image.t) =
  let* () = Utils.Path.mkdirs ~perm:0o700 dest_dir in
  let size = config.full_image_max_size in
  let path_in_library =
    Option.get_exn_or "local files should have a path in library"
      img.source.path_in_library
  in
  let source = Fpath.(config.library_folder // path_in_library) in
  let dest = Fpath.(dest_dir / Paths.Variant.jpeg Full) in
  let* () = mk_parent_dir_path dest in
  let* _ = run_with_log @@ vips_fine_resize ~size ~source ~dest in
  let open Paths in
  if List.exists ~f:(Equal.poly Variant.Thumbnail) cache then
    (* TODO this is a duplicate from Cache.get. A refacoring should be done. *)
    let dest = path_of_variant ~config img Thumbnail in
    let size = config.thumb_max_size in
    mk_thumb ~source ~size ~dest
  else Lwt.return_unit
