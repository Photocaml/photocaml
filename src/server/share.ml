open Lwt.Syntax

let log = Dream.sub_log "photocaml.share"

let handler (request : Dream.request) =
  let config = Config.from_req request in
  let key = Dream.param request "sharing_key" in
  log.debug (fun log -> log "Requested %s" key);
  let%lwt images = Dream.sql request @@ Model.Share.images ~key in
  match images with
  | Ok images ->
      log.info (fun log ->
          log "Found images: %S"
          @@ String.concat ~sep:"; "
               (List.map ~f:(fun i -> i.Model.Image.source.name) images));

      App.Album_view.show_images ~config images
  | Error err ->
      log.error (fun log -> log "Oups: %a" Caqti_error.pp err);
      Dream.not_found request
