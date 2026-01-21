open Model
module Log = (val Config.sub_log "photocaml.cache")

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

let now_warming : (int * Paths.Variant.t, unit Lwt.t) Hashtbl.t =
  Hashtbl.create 64

let warmup (item : Image.t) (variant : Paths.Variant.t)
    ~(make : Fpath.t -> unit Lwt.t) path_in_cache =
  let open Lwt.Syntax in
  let* file_exists = Lwt_unix.file_exists @@ Fpath.to_string path_in_cache in
  if not file_exists then (
    let key = (item.id, variant) in
    match Hashtbl.find_opt now_warming key with
    | Some waiter -> waiter
    | None ->
        let promise, resolve = Lwt.wait () in
        Hashtbl.add now_warming key promise;
        let name = Fpath.basename path_in_cache in
        Log.info (fun log -> log "Creating %S in cache" name);
        let+ () = make path_in_cache in
        Hashtbl.remove now_warming key;
        Lwt.wakeup_later resolve ())
  else Lwt.return_unit

open Lwt.Syntax

let tiles ~config item dir =
  let source = Paths.path_of_variant ~config item Source in
  let* () = Utils.Path.mkdirs ~perm:0o700 (Fpath.parent dir) in
  Process.mk_tiles ~source ~dir

(* TODO we should probably use the process queue to prevent duplicating work *)
let get ~config (item : Image.t) variant =
  let open Paths in
  let* source = source_when_ready ~config item in
  Log.debug (fun l -> l "Source ready for %S" item.source.filename);
  (* Source and Full variants should be ready once the initial processing
     finished, they are not dynamically cached because their creation process is
     quite slow. *)
  let path = path_of_variant ~config item variant in
  match variant with
  | Source -> Lwt.return path
  | Full ->
      let make dest =
        let size = config.full_image_max_size in
        Process.mk_full ~source ~size ~dest
      in
      let+ () = warmup item Tiles ~make path in
      let () =
        Lwt.dont_wait
          (fun () ->
            (* Usually, tiles will be needed soon after the full image *)
            let make = tiles ~config item in
            warmup item variant ~make path)
          ignore
      in
      path
  | Thumbnail ->
      let make dest =
        let size = config.thumb_max_size in
        Process.mk_thumb ~source ~size ~dest
      in
      let+ () = warmup item variant ~make path in
      path
  | Tiles ->
      let make = tiles ~config item in
      let+ () = warmup item variant ~make path in
      path
