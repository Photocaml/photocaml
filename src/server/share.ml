open Lwt.Syntax

let log = Dream.sub_log "photocaml.share"

let handler (request : Dream.request) =
  let config = Config.from_req request in
  let share_key = Dream.param request "sharing_key" in
  let context = Config.Context.make ~share_key config in

  (* We add the share key to the session *)
  log.debug (fun log -> log "Adding share key to session %s" share_key);
  let session = Session.of_request request in
  let%lwt () = Session.update_share session ~share_key in

  match%lwt Dream.sql request @@ Model.Image.images_of_share ~key:share_key with
  | Ok images ->
      log.info (fun log ->
          log "Found images: %S"
          @@ String.concat ~sep:"; "
               (List.map ~f:(fun i -> i.Model.Image.source.name) images));

      Views.Album.show_images ~context request images
  | Error err ->
      log.error (fun log -> log "Oups: %a" Caqti_error.pp err);
      Dream.not_found request

(* let session inner_handler (request : Dream.request) =
   match Dream.session_field request "user" |> Option.map User.decode with
   | Some (Anonymous username) ->
   | None -> inner_handler request *)
