module S = Session
open Model

let log = Dream.sub_log "photocaml.comment"

let authorized request ~item_key =
  (* We look for the share key to the session *)
  let open Lwt_result.Syntax in
  let session = S.of_request request in
  let* share_key =
    S.get_share session
    |> Option.to_result `No_key_in_session
    |> Lwt_result.lift
  in
  log.debug (fun log -> log "Share key is %S" share_key);
  let* share = Dream.sql request (Share.of_key ~share_key) in
  let* share =
    Lwt_result.lift @@ Option.to_result `Share_key_does_not_exists share
  in
  log.debug (fun log ->
      log "Looking for item %S in share %S" item_key share.key);
  Dream.sql request (Share.is_image_of_share ~image_key:item_key share)

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list (pair string string) fmt fields

let post ~config request =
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
        let* authorized = authorized request ~item_key in
        if authorized then
          let%lwt () = S.update_username ~username @@ S.of_request request in
          let* () =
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

let messages_of_comments ~session_id =
  List.map
    ~f:(fun { Comment.text; id; author = Anonymous { id = user_id; username } }
       ->
      let editor = String.equal session_id user_id in
      { Messages.Comment.id; text; username; editor })

let list request =
  let item_key = Dream.param request "item_key" in
  match%lwt authorized request ~item_key with
  | Ok true -> (
      log.debug (fun log -> log "Looking for item %S's comments" item_key);
      match%lwt Dream.sql request (Comment.for_item ~item_key) with
      | Ok messages ->
          List.iter
            ~f:(fun c ->
              log.debug (fun log -> log "Found comment %S" c.Comment.text))
            messages;
          let session_id = Dream.session_id request in
          let messages = messages_of_comments ~session_id messages in
          Dream.json @@ Messages.Comment.encode_multi messages
      | Error c -> raise @@ Caqti_error.Exn c)
  | Ok false -> Dream.empty `Unauthorized
  | Error _ -> Dream.not_found request

let show request =
  let item_key = Dream.param request "item_key" in
  match%lwt authorized request ~item_key with
  | Ok true ->
      Dream.html @@ Views.Comments.html_to_string
      @@ Views.Comments.html request item_key
  | Ok false -> Dream.empty `Unauthorized
  | Error _ -> Dream.not_found request
