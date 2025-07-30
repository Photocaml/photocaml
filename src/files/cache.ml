open Model

let log = Config.sub_log "photocaml.cache"

(* todo: factor these in utils *)
let full_size ~(config : Config.t) image =
  let source_width, source_height = Image.size image in
  let max_dim = max source_width source_height in
  let max_size = config.full_image_max_size in
  if max_size > max_dim then (source_width, source_height)
  else if source_width > source_height then
    let factor = float_of_int max_size /. float_of_int source_width in
    (max_size, int_of_float (factor *. float_of_int source_height) + 1)
  else
    let factor = float_of_int max_size /. float_of_int source_height in
    (int_of_float (factor *. float_of_int source_width) + 1, max_size)

let thumb_size ~(config : Config.t) image =
  let source_width, source_height = Image.size image in
  let max_dim = max source_width source_height in
  let max_size = config.thumb_max_size in
  if max_size > max_dim then (source_width, source_height)
  else if source_width > source_height then
    let factor = float_of_int max_size /. float_of_int source_width in
    (max_size, int_of_float (factor *. float_of_int source_height) + 1)
  else
    let factor = float_of_int max_size /. float_of_int source_height in
    (int_of_float (factor *. float_of_int source_width) + 1, max_size)

let warmup ~(make : Fpath.t -> unit Lwt.t) path_in_cache =
  let open Lwt.Syntax in
  let* file_exists = Lwt_unix.file_exists @@ Fpath.to_string path_in_cache in
  if not file_exists then (
    let name = Fpath.basename path_in_cache in
    log.info (fun log -> log "Creating %S in cache" name);
    make path_in_cache)
  else Lwt.return_unit

open Lwt.Syntax

let tiles ~config ~source item dir =
  let source = Paths.path_of_variant ~config ~source item Source in
  let* () = Utils.Path.mkdirs ~perm:0o700 (Fpath.parent dir) in
  Process.mk_tiles ~source ~dir

(* TODO we should probably use the process queue to prevent duplicating work *)
let get ~config (item : Image.t) variant =
  let open Paths in
  let* source = source_when_ready ~config item in
  log.debug (fun l -> l "Source ready for %S" item.source.name);
  (* Source and Full variants should be ready once the initial processing
     finished, they are not dynamically cached because their creation process is
     quite slow. *)
  let path = path_of_variant ~config ~source item variant in
  match variant with
  | Source -> Lwt.return path
  | Full ->
      let make dest =
        let size = config.full_image_max_size in
        let source = path_of_variant ~config ~source item Source in
        let* () = Utils.Path.mkdirs ~perm:0o700 (Fpath.parent dest) in
        Process.mk_full ~size ~source ~dest
      in
      let+ () = warmup ~make path in
      let () =
        Lwt.async (fun () ->
            (* Usually, tiles will be needed soon after the full image *)
            let make = tiles ~config ~source item in
            warmup ~make path)
      in
      path
  | Thumbnail ->
      let make dest =
        let size = config.thumb_max_size in
        let source = path_of_variant ~config ~source item Source in
        let* () = Utils.Path.mkdirs ~perm:0o700 (Fpath.parent dest) in
        Process.mk_thumb ~size ~source ~dest
      in
      let+ () = warmup ~make path in
      path
  | Tiles ->
      let make = tiles ~config ~source item in
      let+ () = warmup ~make path in
      path
