module S = Session
open Model

let log = Config.sub_log "photocaml.api.comment"

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list ~pp_sep:pp_force_newline (pair string string) fmt fields

let can action (img : Image.t) = Model.Rights.Image (img, action)

let post request ~body ~username ~share_key ~album_key uuid =
  let open Lwt_result.Syntax in
  let* item = Dream.sql request (Image.find_by_key' ~uuid) in
  let* share =
    Option.map
      (fun share_key -> Dream.sql request (Share.of_key' ~share_key))
      share_key
    |> function
    | Some share -> Lwt_result.map Option.some share
    | None -> Lwt_result.return None
  in
  let* album =
    match (album_key, share) with
    | Some album_key, _ ->
        Dream.sql request (Album.find_by_uuid ~uuid:album_key)
    | None, Some share -> Lwt_result.return share.album
    | None, None -> Lwt.return_error `Bad_Request
  in
  let%lwt () = S.update_username ~username @@ S.of_request request in
  Session.handle_with_user_if_authorized request (can `Comment item)
    ~else_:(fun _ -> Lwt_result.ok @@ Dream.empty `Unauthorized)
    (function
      | User { id = user } ->
      let open Lwt_result.Syntax in
      let* _ = Dream.sql request (Comment.insert item album share ~body user) in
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
          ("f_album_key", album_key);
          ("f_body", body);
          ("f_image_key", item_key);
          ("f_share_key", share_key);
          ("f_username", username);
        ] ->
        log.debug (fun log ->
            log
              "Post:\n\
               share_key = %S\n\
               album_key = %S\n\
               item_key = %S\n\
               body = %S\n\
               username = %S"
              share_key album_key item_key body username);
        let share_key = Uuidm.of_string share_key in
        let album_key = Uuidm.of_string album_key in
        Option.map_or
          ~default:(Lwt_result.ok @@ Dream.empty `Bad_Request)
          (post request ~body ~username ~share_key ~album_key)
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
  | Error `Bad_Request -> Dream.empty `Bad_Request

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

let with_auth_and_share request f =
  let share_key = Dream.param request "share_key" in
  Uuidm.of_string share_key
  |> Option.map_or ~default:(Dream.empty `Bad_Request) (fun share_key ->
         let session = S.of_request request in
         let shares = S.get_shares session in
         Session.handle_with_authorized_user_exn request
           (Share (share_key, shares, `Read))
         @@ fun (User user) ->
         let open Lwt_result.Syntax in
         Lwt_result.get_or_s ~default:(Dream.empty `Internal_Server_Error)
         @@
         let* share = Dream.sql request (Share.of_key' ~share_key) in
         f user share)

let with_auth_and_album request f =
  (* TODO This really needs a rework *)
  let album_key = Dream.param request "album_key" in
  Uuidm.of_string album_key
  |> Option.map_or ~default:(Dream.empty `Bad_Request) (fun uuid ->
         Lwt_result.get_or_s ~default:(Dream.empty `Bad_Request)
         @@
         let open Lwt_result.Syntax in
         let* album = Dream.sql request (Album.find_by_uuid ~uuid) in
         Lwt_result.ok
           ( (* TODO should handle_with_authorized_user_exn be a result too ?*)
             Session.handle_with_authorized_user_exn request
               (Album (album, `Read))
           @@ fun (Registered_user user) ->
             Lwt_result.get_or_s
               ~default:(Dream.empty `Internal_Server_Error)
               (f user album) ))

let of_share request =
  with_auth_and_share request @@ fun user share ->
  let open Lwt_result.Syntax in
  let* messages = Dream.sql request (Comment.for_share share) in
  let messages = List.map ~f:(Comment.to_message user.id) messages in
  Dream.json (Messages.Comment.encode_multi messages) |> Lwt_result.ok

let live_stream (album : Album.t) =
  let messages_stream, push_message = Lwt_stream.create () in
  let subscription =
    Comment.Publication.subscribe album.id (fun message ->
        push_message (Some message))
  in

  let () =
    Lwt.async (fun () ->
        let rec f () =
          Comment.Publication.post album.id Messages.Comment.dummy;
          let sleep = Lwt_unix.sleep 2. in
          Lwt.bind sleep f
        in
        f ())
  in
  try%lwt
    Dream.stream
      ~headers:[ ("Content-Type", "text/event-stream") ]
      (fun stream ->
        let open Lwt.Syntax in
        try%lwt
          let+ () =
            Lwt_stream.iter_s
              (fun _message ->
                try%lwt
                  log.error (fun l -> l "Pushing message");
                  let* () = Dream.write stream "data: pouet\n\n" in
                  let+ () = Dream.flush stream in
                  log.error (fun l -> l "Successful write")
                with exn ->
                  log.error (fun l -> l "Error write");
                  Lwt.reraise exn)
              messages_stream
          in
          Comment.Publication.unsubscribe subscription
        with exn ->
          log.error (fun l -> l "Error error");
          Lwt.reraise exn)
  with exn ->
    let () = Comment.Publication.unsubscribe subscription in
    Lwt.reraise exn

let of_share_live request =
  with_auth_and_share request @@ fun user share ->
  let open Lwt_result.Syntax in
  let* comments = Dream.sql request (Comment.for_share share) in
  let _messages = List.map ~f:(Comment.to_message user.id) comments in
  Lwt_result.ok (live_stream share.album)

let of_album_live request =
  with_auth_and_album request @@ fun user album ->
  let open Lwt_result.Syntax in
  let* comments = Dream.sql request (Comment.for_album album) in
  let _messages = List.map ~f:(Comment.to_message (Registered user)) comments in
  Lwt_result.ok (live_stream album)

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
            match%lwt Dream.sql request (Comment.for_album album) with
            | Ok messages ->
                let messages =
                  List.map ~f:(Comment.to_message (Registered user)) messages
                in
                Dream.json @@ Messages.Comment.encode_multi messages
            | Error _ -> Dream.empty `Internal_Server_Error)
