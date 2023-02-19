open Model
open Lwt.Syntax

let log = Dream.sub_log "photocaml.share"

let handler (request : Dream.request) =
  let config = Config.from_req request in
  let share_key = Dream.param request "sharing_key" in
  let context = Config.Context.make ~share_key config in

  (* We add the share key to the session *)
  log.debug (fun log -> log "Adding share key to session %s" share_key);
  let%lwt () = Dream.set_session_field request Share.session_field share_key in

  match%lwt Dream.sql request @@ Model.Share.images ~key:share_key with
  | Ok images ->
      log.info (fun log ->
          log "Found images: %S"
          @@ String.concat ~sep:"; "
               (List.map ~f:(fun i -> i.Model.Image.source.name) images));

      App.Album_view.show_images ~context request images
  | Error err ->
      log.error (fun log -> log "Oups: %a" Caqti_error.pp err);
      Dream.not_found request

(* let session inner_handler (request : Dream.request) =
   match Dream.session_field request "user" |> Option.map User.decode with
   | Some (Anonymous username) ->
   | None -> inner_handler request *)
