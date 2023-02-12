open Lwt.Syntax
open Model

let log = Dream.sub_log "photocaml.album_view"

let show_images ~config images =
  let images =
    List.sort
      ~cmp:(fun i1 i2 -> String.compare i1.Image.source.path i2.source.path)
      images
  in
  Dream.html (Templates.App.body ~config images)

let get_images (module Db : Caqti_lwt.CONNECTION) ~(config : Config.t) path =
  let _path_in_data =
    Filename.concat config.data_folder
    @@ String.concat ~sep:Filename.dir_sep path
  in
  let%lwt images = Db.collect_list Model.Image.Query.select_all () in
  match images with
  | Ok images ->
      log.debug (fun log -> log "Found %i images" @@ List.length images);
      show_images ~config images
  | Error err ->
      log.error (fun log -> log "Error fetching images: %a" Caqti_error.pp err);
      raise @@ Caqti_error.Exn err

let get_images_handler (req : Dream.request) =
  (* TODO move ouside of dream *)
  let config = Config.from_req req in
  let path = Dream.(from_path @@ target req) in
  log.info (fun log -> log "Looking for images in %S" @@ Dream.to_path path);
  try Dream.sql req (fun db -> get_images db ~config path)
  with Not_found -> Dream.not_found req
