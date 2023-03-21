open Lwt.Syntax
open Model

let log = Dream.sub_log "photocaml.album_view"

let show_images ~title ~context request images =
  let images =
    List.sort
      ~cmp:(fun i1 i2 -> Fpath.compare i1.Image.source.path i2.source.path)
      images
  in
  Dream.html (Templates.App.body ~context request images)

let get_images (module Db : Caqti_lwt.CONNECTION) ~(context : Config.Context.t)
    request path =
  let%lwt images = Db.collect_list Model.Image.Query.select_all () in
  match images with
  | Ok images ->
      log.debug (fun log -> log "Found %i images" @@ List.length images);
      show_images ~context request images
  | Error err ->
      log.error (fun log -> log "Error fetching images: %a" Caqti_error.pp err);
      raise @@ Caqti_error.Exn err

let get_images_handler (req : Dream.request) =
  (* TODO move ouside of dream *)
  let config = Config.from_req req in
  let context = Config.Context.make config in
  let path = Dream.(from_path @@ target req) in
  log.info (fun log -> log "Looking for images in %S" @@ Dream.to_path path);
  try Dream.sql req (fun db -> get_images db ~context req path)
  with Not_found -> Dream.not_found req
