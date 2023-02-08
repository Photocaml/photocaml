let log = Dream.sub_log "photocaml.cache"

type component = Thumbnail | Full | Tiles

let folder_for ~(config : Config.t) ~(image : Image.source) =
  Filename.concat config.cache_folder image.path_in_data

let meta_for ~(config : Config.t) ~(image : Image.source) =
  let name = Filename.basename image.path |> Filename.chop_extension in
  let path_in_data = String.(drop (length config.data_folder + 1) image.path) in
  let folder = Filename.concat config.cache_folder path_in_data in
  let name = Format.sprintf "meta_%s.meta" name in
  Filename.concat folder name

let thumbnail_for ~(config : Config.t) ~image =
  let folder = folder_for ~config ~image in
  let name = Format.sprintf "thumb_%s.jpg" image.name in
  Filename.concat folder name

let full_for ~(config : Config.t) ~image =
  let folder = folder_for ~config ~image in
  let name = Format.sprintf "full_%s.jpg" image.name in
  Filename.concat folder name

let tiles_for ~(config : Config.t) ~image =
  let folder = folder_for ~config ~image in
  let name = Format.sprintf "%s_files" image.name in
  Filename.concat folder name

let full_size ~(config : Config.t) ~image =
  let source_width, source_height = Image.size image in
  let max_dim = max source_width source_height in
  let max_size = config.full_image_max_size in
  if max_size > max_dim then (source_width, source_height)
  else if source_width > source_height then
    let factor = float_of_int max_size /. float_of_int source_width in
    (max_size, int_of_float (factor *. float_of_int source_height))
  else
    let factor = float_of_int max_size /. float_of_int source_height in
    (int_of_float (factor *. float_of_int source_width), max_size)

let try_ (type a) ~cache_path ~(make : string -> a Lwt.t)
    ~(read : string -> a Lwt.t) image =
  let open Lwt.Syntax in
  let path_in_cache = cache_path ~image in
  let* file_exists = Lwt_unix.file_exists path_in_cache in
  if not file_exists then (
    log.info (fun log -> log "Creating %s" path_in_cache);
    make path_in_cache)
  else read path_in_cache
