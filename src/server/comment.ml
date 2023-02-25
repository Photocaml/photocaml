open Model

let log = Dream.sub_log "photocaml.comment"

let authorized request ~item_key =
  (* We look for the share key to the session *)
  let open Lwt_result.Syntax in
  let* share_key =
    Dream.session_field request Share.session_field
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
    | `Ok [ ("f_body", body); ("f_image_key", item_key) ] ->
        let open Lwt_result.Syntax in
        let open Model in
        log.debug (fun log ->
            log "Post:\nitem_key = %S\nbody = %S" item_key body);
        let* authorized = authorized request ~item_key in
        if authorized then
          let* () =
            Dream.sql request
              (Comment.insert ~item_key ~body (User.Anonymous "ulysse"))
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
      Dream.empty `Bad_Request
  | Error (#Caqti_error.call_or_retrieve as err) ->
      log.error (fun log -> log "Caqti error: %a" Caqti_error.pp err);
      Dream.empty `Bad_Request

type message = { text : string } [@@deriving yojson]
type messages = message list [@@deriving yojson]

let messages_of_comments = List.map ~f:(fun { Comment.text; _ } -> { text })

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
          yojson_of_messages @@ messages_of_comments messages
          |> Yojson.Safe.to_string |> Dream.json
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
