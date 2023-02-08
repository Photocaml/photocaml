let log = Dream.sub_log "photocaml.process"

open Image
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
let identity_command source = ("", [| "exiftool"; "-csv"; source |])

let magick_resize_command ~size ~source ~dest =
  let size = Format.sprintf "%ix%i>" size size in
  let cmd =
    ("", [| "convert"; source; "-resize"; size; "-quality"; "65"; dest |])
  in
  log.debug (fun log -> log "%a" pp_command cmd);
  cmd
(* Format.sprintf "magick %s -resize %ix%i\\> %s"
   source size size dest *)

let vips_dzsave ~source ~dir name =
  (* Format.sprintf "vips dzsave %s %s --tile-size=254 --overlap=1 --suffix=\".jpg[Q=90]\""
     source *)
  (* (Filename.concat dir name); *)
  let dest = Filename.concat dir name in
  let source = Format.sprintf "%s[autorotate]" source in
  ( "",
    [|
      "vips";
      "dzsave";
      source;
      dest;
      "--tile-size=254";
      "--overlap=1";
      "--suffix=.jpg[Q=80]";
    |] )

let get_metadata image = Lwt_process.pread @@ identity_command image

let make_metadata source =
  let+ meta = get_metadata source in
  Metadata.parse meta

let make_thumb ~(config : Config.t) image =
  Cache.try_
    ~cache_path:(Cache.thumbnail_for ~config)
    image
    ~make:(fun dest ->
      run_with_log @@ magick_resize_command ~size:250 ~source:image.path ~dest)
    ~read:(fun _ -> Lwt.return ())

let make_full ~(config : Config.t) image =
  Cache.try_ ~cache_path:(Cache.full_for ~config) image
    ~make:(fun dest ->
      let size = config.full_image_max_size in
      run_with_log @@ magick_resize_command ~size ~source:image.path ~dest)
    ~read:(fun _ -> Lwt.return ())

let make_tiles ~(config : Config.t) image =
  Cache.try_ ~cache_path:(Cache.tiles_for ~config) image
    ~make:(fun dest ->
      let dir = Cache.folder_for ~config ~image in
      run_with_log @@ vips_dzsave ~source:image.path ~dir image.name)
    ~read:(fun _ -> Lwt.return ())

let make_meta ~(config : Config.t) image =
  Cache.try_ ~cache_path:(Cache.meta_for ~config) image
    ~make:(fun dest ->
      let* metadata = make_metadata image.path in
      let+ () = Metadata.write metadata dest in
      metadata)
    ~read:(fun dest -> Metadata.read dest)

let process ~(config : Config.t) ~components ~cache_folder t =
  if not @@ Sys.file_exists cache_folder then (
    log.debug (fun log -> log "Make cache folder %s" cache_folder);
    Utils.Path.mkdir_multi ~path:cache_folder Config.cache_dir_permissions);
  Lwt_list.iter_p
    (function
      | Cache.Thumbnail -> make_thumb ~config t
      | Full -> make_full ~config t
      | Tiles -> make_tiles ~config t)
    components

let image ~(config : Config.t) ?(cache = [ Cache.Thumbnail ]) image =
  let cache_folder = Cache.folder_for ~config ~image in
  let* () = process ~config ~components:cache ~cache_folder image in
  Image.make ~make_meta:(make_meta ~config) image
