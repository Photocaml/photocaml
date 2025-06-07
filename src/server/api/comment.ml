module S = Session
open Model

let log = Config.sub_log "photocaml.api.comment"

let authorized request ~item_key =
  (* We look for the share key in the session *)
  let session = S.of_request request in
  let allowed_shares = S.get_shares session |> String.Set.to_list in
  Lwt_list.exists_s
    (fun share_key ->
      log.debug (fun log -> log "Share key is %S" share_key);
      match%lwt Dream.sql request (Share.of_key ~share_key) with
      | Ok (Some share) -> (
          log.debug (fun log ->
              log "Looking for item %S in share %S (Album = %S) " item_key
                share.key share.album.name);
          match%lwt
            Dream.sql request
              (Image.is_image_of_share ~image_key:item_key share)
          with
          | Ok true -> Lwt.return true
          | _ -> Lwt.return false)
      | _ -> Lwt.return false)
    allowed_shares

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list ~pp_sep:pp_force_newline (pair string string) fmt fields

let post request =
  let%lwt result =
    match%lwt Dream.form request with
    | `Ok (("f_body", body) :: _) when String.(trim body |> is_empty) ->
        Lwt_result.ok @@ Dream.empty `Bad_Request
    | `Ok [ ("f_body", _); ("f_image_key", _); ("f_username", username) ]
      when String.(trim username |> is_empty) ->
        Lwt_result.ok @@ Dream.empty `Bad_Request
    | `Ok
        [
          ("f_body", body); ("f_image_key", item_key); ("f_username", username);
        ] ->
        let open Lwt_result.Syntax in
        let open Model in
        log.debug (fun log ->
            log "Post:\nitem_key = %S\nbody = %S\nusername = %S" item_key body
              username);
        let%lwt authorized = authorized request ~item_key in
        if authorized then
          let%lwt () = S.update_username ~username @@ S.of_request request in
          let* _ =
            let id = Dream.session_id request in
            Dream.sql request
              (Comment.insert ~item_key ~body (User.Anonymous { id; username }))
          in
          Lwt_result.ok @@ Dream.empty `OK
        else Lwt_result.ok @@ Dream.empty `Unauthorized
    | `Ok l ->
        log.debug (fun log ->
            log "Post: unexpected post fields:\n%a" pp_fields l);
        Lwt_result.ok @@ Dream.empty `Bad_Request
    | _ -> Lwt_result.ok @@ Dream.empty `Bad_Request
  in
  match result with
  | Ok r -> Lwt.return r
  | Error (`Share_key_does_not_exists | `No_key_in_session) ->
      log.error (fun log -> log "Failed to get or verify share key.");
      Dream.empty `Unauthorized
  | Error (#Caqti_error.call_or_retrieve as err) ->
      log.error (fun log -> log "Caqti error: %a" Caqti_error.pp err);
      Dream.empty `Bad_Request

let delete request =
  let id = Dream.param request "comment_id" |> int_of_string in
  let session_id = Dream.session_id request in
  match%lwt Dream.sql request (Comment.delete ~id ~session_id) with
  | Ok () -> Dream.empty `No_Content
  | _ -> Dream.empty `Unauthorized

let list request =
  let item_key = Dream.param request "item_key" in
  if%lwt authorized request ~item_key then (
    log.debug (fun log -> log "Looking for item %S's comments" item_key);
    match%lwt Dream.sql request (Comment.for_item ~item_key) with
    | Ok messages ->
        let session_id = Dream.session_id request in
        let messages = List.map ~f:(Comment.to_message ~session_id) messages in
        Dream.json @@ Messages.Comment.encode_multi messages
    | Error c -> raise @@ Caqti_error.Exn c)
  else Dream.empty `Unauthorized

let of_share request =
  let share_key = Dream.param request "share_key" in
  let session = S.of_request request in
  if S.get_shares session |> String.Set.mem share_key then
    match%lwt Dream.sql request (Comment.for_share ~share_key) with
    | Ok messages ->
        let session_id = Dream.session_id request in
        let messages = List.map ~f:(Comment.to_message ~session_id) messages in
        Dream.json @@ Messages.Comment.encode_multi messages
    | Error _ -> Dream.empty `Internal_Server_Error
  else Dream.empty `Unauthorized
