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

let now_warming : (int * Paths.Variant.t, unit Miou.t) Hashtbl.t =
  Hashtbl.create 64

let warmup (item : Image.t) (variant : Paths.Variant.t)
    ~(make : Fpath.t -> unit) path_in_cache =
  let file_exists = Miounix.file_exists path_in_cache in
  if not file_exists then (
    let key = (item.id, variant) in
    match Hashtbl.find_opt now_warming key with
    | Some waiter -> waiter
    | None ->
        let promise =
          Miou.async (fun () ->
              let name = Fpath.basename path_in_cache in
              Log.info (fun log -> log "Creating %S in cache" name);
              let () = make path_in_cache in
              Hashtbl.remove now_warming key)
        in
        Hashtbl.add now_warming key promise;
        promise)
  else Miou.async Fun.id

let tiles ~config item dir =
  let source = Paths.path_of_variant ~config item Source in
  let _ = Utils.Path.mkdirs ~perm:0o700 (Fpath.parent dir) in
  Process.mk_tiles ~source ~dir

(* TODO we should probably use the process queue to prevent duplicating work *)
let get ~config (item : Image.t) variant =
  let open Paths in
  let source = source_when_ready ~config item in
  Log.debug (fun l -> l "Source ready for %S" item.source.filename);
  (* Source and Full variants should be ready once the initial processing
     finished, they are not dynamically cached because their creation process is
     quite slow. *)
  let path = path_of_variant ~config item variant in
  match variant with
  | Source -> path
  | Full ->
      let make dest =
        let size = config.full_image_max_size in
        Process.mk_full ~source ~size ~dest
      in
      let () = Miou.await_exn @@ warmup item Tiles ~make path in
      let _ =
        (* Usually, tiles will be needed soon after the full image *)
        let make = tiles ~config item in
        warmup item variant ~make path
      in
      path
  | Thumbnail ->
      let make dest =
        let size = config.thumb_max_size in
        Process.mk_thumb ~source ~size ~dest
      in
      let () = Miou.await_exn @@ warmup item variant ~make path in
      path
  | Tiles ->
      let make = tiles ~config item in
      let () = Miou.await_exn @@ warmup item variant ~make path in
      path
