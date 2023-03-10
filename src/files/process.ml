let log = Dream.sub_log "photocaml.process"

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

let magick_resize_command ~size ~source ~dest =
  let size = Format.sprintf "%ix%i>" size size in
  let cmd =
    ( "",
      [|
        "convert";
        Fpath.to_string source;
        "-resize";
        size;
        "-quality";
        "65";
        Fpath.to_string dest;
      |] )
  in
  log.debug (fun log -> log "%a" pp_command cmd);
  cmd
(* Format.sprintf "magick %s -resize %ix%i\\> %s"
   source size size dest *)

let vips_dzsave ~source ~dir name =
  (* Format.sprintf "vips dzsave %s %s --tile-size=254 --overlap=1 --suffix=\".jpg[Q=90]\""
     source *)
  (* (Filename.concat dir name); *)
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

let get_metadata image = Lwt_process.pread @@ identity_command image

let get_metadata source =
  let+ meta = get_metadata source in
  Metadata.parse meta

let make_thumb ~(config : Config.t) (image : Image.t) =
  Cache.try_
    ~cache_path:(Cache.thumbnail_for ~config)
    image
    ~make:(fun dest ->
      run_with_log
      @@ magick_resize_command ~size:250 ~source:image.source.path ~dest)
    ~read:(fun _ -> Lwt.return ())

let make_full ~(config : Config.t) (image : Image.t) =
  Cache.try_ ~cache_path:(Cache.full_for ~config) image
    ~make:(fun dest ->
      let size = config.full_image_max_size in
      run_with_log
      @@ magick_resize_command ~size ~source:image.source.path ~dest)
    ~read:(fun _ -> Lwt.return ())

let make_tiles ~(config : Config.t) (image : Image.t) =
  Cache.try_ ~cache_path:(Cache.tiles_for ~config) image
    ~make:(fun dest ->
      let dir = Cache.folder_for ~config image in
      run_with_log
      @@ vips_dzsave ~source:image.source.path ~dir image.source.name)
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

let source pool ~(config : Config.t) ?(cache = [ Cache.Thumbnail ]) source =
  (* Does this image already have a uuid ? *)
  let%lwt image = Image.make ~config pool ~get_metadata source in
  let%lwt () = image_cache ~config ~components:cache image in
  Lwt.return image
