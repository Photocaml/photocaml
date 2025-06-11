module S = Session
open Model

let log = Config.sub_log "photocaml.api.comment"

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list ~pp_sep:pp_force_newline (pair string string) fmt fields

let can action (img : Image.t) = Model.Rights.Image (img, action)

let post request ~body ~username uuid =
  match%lwt Dream.sql request (Image.find_by_key ~uuid) with
  | Error _ -> Lwt_result.ok @@ Dream.empty `Bad_Request
  | Ok None -> Lwt_result.ok @@ Dream.empty `Not_Found
  | Ok (Some item) ->
      Session.handle_with_user_if_authorized request (can `Comment item)
        ~else_:(fun _ -> Lwt_result.ok @@ Dream.empty `Unauthorized)
        (function
          | User { id = user } ->
          let%lwt () = S.update_username ~username @@ S.of_request request in
          let open Lwt_result.Syntax in
          let* _ = Dream.sql request (Comment.insert item ~body user) in
          Lwt_result.ok @@ Dream.empty `OK)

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
        log.debug (fun log ->
            log "Post:\nitem_key = %S\nbody = %S\nusername = %S" item_key body
              username);
        Option.map_or
          ~default:(Lwt_result.ok @@ Dream.empty `Bad_Request)
          (post request ~body ~username)
        @@ Uuidm.of_string item_key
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
  match%lwt Dream.sql request (Comment.by_id ~id) with
  | Error _ -> Dream.empty `Bad_Request
  | Ok comment -> (
      Session.handle_with_authorized_user_exn request (Comment (comment, `Edit))
      @@ fun (User _user) ->
      match%lwt Dream.sql request (Comment.delete ~id:comment.id) with
      | Ok () -> Dream.empty `No_Content
      | _ -> Dream.empty `Unauthorized)

let list request =
  let item_key = Dream.param request "item_key" in
  Uuidm.of_string item_key
  |> Option.map_or ~default:(Dream.empty `Bad_Request) (fun uuid ->
         match%lwt Dream.sql request (Image.find_by_key ~uuid) with
         | Error _ -> Dream.empty `Bad_Request
         | Ok None -> Dream.empty `Not_Found
         | Ok (Some ({ id = item_id; _ } as item)) -> (
             Session.handle_with_authorized_user_exn request (can `Read item)
             @@ fun (User user) ->
             log.debug (fun log ->
                 log "Looking for item %S's comments" item_key);
             match%lwt Dream.sql request (Comment.for_item ~item_id) with
             | Ok messages ->
                 let messages =
                   List.map ~f:(Comment.to_message user.id) messages
                 in
                 Dream.json @@ Messages.Comment.encode_multi messages
             | Error c -> raise @@ Caqti_error.Exn c))

let of_share request =
  let share_key = Dream.param request "share_key" in
  Uuidm.of_string share_key
  |> Option.map_or ~default:(Dream.empty `Bad_Request) (fun share_key ->
         let session = S.of_request request in
         let shares = S.get_shares session in
         Session.handle_with_authorized_user_exn request
           (Share (share_key, shares, `Read))
         @@ fun (User user) ->
         match%lwt Dream.sql request (Comment.for_share ~share_key) with
         | Ok messages ->
             let messages = List.map ~f:(Comment.to_message user.id) messages in
             Dream.json @@ Messages.Comment.encode_multi messages
         | Error e ->
             ignore @@ Utils.Error_handling.log_caqti_error log e;
             Dream.empty `Internal_Server_Error)

let of_album request =
  let open Lwt.Syntax in
  let album_key = Dream.param request "album_key" in
  Uuidm.of_string album_key
  |> Option.map_or ~default:(Dream.empty `Bad_Request) (fun uuid ->
         let* album = Dream.sql request (Album.find_by_uuid ~uuid) in
         album
         |> Result.map_or ~default:(Dream.empty `Bad_Request) @@ fun album ->
            Session.handle_with_authorized_user_exn request
              (Album (album, `Read))
            @@ fun (Registered_user user) ->
            match%lwt
              Dream.sql request (Comment.for_album ~album_id:album.id)
            with
            | Ok messages ->
                let messages =
                  List.map ~f:(Comment.to_message (Registered user)) messages
                in
                Dream.json @@ Messages.Comment.encode_multi messages
            | Error _ -> Dream.empty `Internal_Server_Error)
