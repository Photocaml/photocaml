open Model

let log = Config.sub_log "photocaml.cache"

type component = Thumbnail | Full | Tiles

let component_of_string = function
  | "thumb" -> Some Thumbnail
  | "full" -> Some Full
  | "tiles" -> Some Tiles
  | _ -> None

let component_to_string = function
  | Thumbnail -> "thumb"
  | Full -> "full"
  | Tiles -> "tiles"

let folder_for ?root ~(config : Config.t) (image : Image.t) =
  let root = Option.value ~default:config.cache_folder root in
  let uuid = Utils.Uuid.to_string image.uuid in
  Fpath.(root / uuid)

let thumbnail_for ?root ~(config : Config.t) image =
  let folder = folder_for ?root ~config image in
  let name = "thumbs.jpg" in
  Fpath.(folder / name)

let full_for ?root ~(config : Config.t) image =
  let folder = folder_for ?root ~config image in
  let name = "full.jpg" in
  Fpath.(folder / name)

let tiles_for ?root ~(config : Config.t) image =
  let folder = folder_for ?root ~config image in
  let name = "files" in
  Fpath.(folder / name)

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

let try_ (type a) ~cache_path ~(make : Fpath.t -> a Lwt.t)
    ~(read : Fpath.t -> a Lwt.t) image =
  let open Lwt.Syntax in
  let path_in_cache = cache_path image in
  let* file_exists = Lwt_unix.file_exists @@ Fpath.to_string path_in_cache in
  if not file_exists then (
    let name = Fpath.basename path_in_cache in
    log.info (fun log -> log "Creating %S in cache" name);
    make path_in_cache)
  else read path_in_cache
