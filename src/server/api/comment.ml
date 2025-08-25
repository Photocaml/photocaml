module S = Session
open Model
open Lwt_result.Syntax

let log = Config.sub_log "photocaml.api.comment"

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list ~pp_sep:pp_force_newline (pair string string) fmt fields

let can action (img : Image.t) = Model.Rights.Image (img, action)

let post (config : Config.t) request ~body ~username ~share_key ~album_key uuid
    =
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
      let* _ =
        let body = Some body in
        Dream.sql request
          (Comment.insert config item album share ~reaction:None ~body user)
      in
      Lwt_result.ok @@ Dream.empty `OK)

let post ~config request =
  let%lwt result =
    match%lwt Dream.form request with
    (* TODO That's too britle ! *)
    | `Ok
        [
          ("f_album_key", _);
          ("f_body", body);
          ("f_image_key", _);
          ("f_share_key", _);
          ("f_username", username);
        ]
      when String.(trim body |> is_empty)
           || String.(trim username |> is_empty)
           || Result.is_error (Account.validate_username username) ->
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
          (post config request ~body ~username ~share_key ~album_key)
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
  Dream.param request "comment_uuid"
  |> Uuidm.of_string
  |> Option.map_or ~default:(Dream.empty `Bad_Request) @@ fun uuid ->
     match%lwt Dream.sql request (Comment.by_uuid uuid) with
     | Error _ -> Dream.empty `Bad_Request
     | Ok comment -> (
         Session.handle_with_authorized_user_exn request
           (Comment (comment, `Edit))
         @@ fun (User _user) ->
         match%lwt Dream.sql request (Comment.delete comment) with
         | Ok () -> Dream.empty `OK
         | _ -> Dream.empty `Internal_Server_Error)

let with_auth_and_share request f =
  let share_key = Dream.param request "share_key" in
  Uuidm.of_string share_key
  |> Option.map_or ~default:(Dream.empty `Bad_Request) (fun share_key ->
         let session = S.of_request request in
         let shares = S.get_shares session in
         Session.handle_with_authorized_user_exn request
           (Share (share_key, shares, `Read))
         @@ fun (User user) ->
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
  let* messages = Dream.sql request (Comment.for_share share) in
  let messages = List.map ~f:(Comment.to_message user.id) messages in
  Dream.json (Messages.Comment.encode_multi messages) |> Lwt_result.ok

let live_stream request user initial_messages kind =
  Dream.websocket @@ fun websocket ->
  let open Lwt.Syntax in
  (* The first message from the client must contain a valid CSRF token *)
  let* token =
    Lwt.pick
      [
        Dream.receive websocket;
        (let+ () = Lwt_unix.sleep 5. in
         log.debug (fun l -> l "[SEC][WS] Token check timeout.");
         None);
      ]
  in
  match%lwt
    token
    |> Option.map_or ~default:(Lwt.return `Invalid)
         (Dream.verify_csrf_token request)
  with
  | `Expired _ | `Invalid | `Wrong_session ->
      log.debug (fun l -> l "Closing websocket");
      Dream.close_websocket websocket
  | `Ok ->
      let messages_stream, push_message = Lwt_stream.create () in
      let subscription =
        match kind with
        | Shared.Types.Album { Album.id; _ } ->
            Comment.Publication.subscribe id (fun comment ->
                push_message (Some comment))
        | Share { Share.id; album; _ } ->
            let id =
              Option.get_exn_or "should not happen" id
              (*TODO*)
            in
            Comment.Publication.subscribe album.id (fun comment ->
                (* TODO, this is not satisfing ! *)
                let values =
                  List.filter
                    ~f:(fun { Comment.share_id; _ } ->
                      Option.map_or ~default:false (Int.equal id) share_id)
                    comment.values
                in
                if not (List.is_empty values) then
                  push_message (Some { comment with values }))
      in
      let rec pinger () =
        let* () = Lwt_unix.sleep 30. in
        (* disclaimer: not a standard ping and we don't expect a pong. This is
           just a mean to prevent the nginx reverse proxy from closing the
           connexion. *)
        let* () = Dream.send websocket "ping" in
        pinger ()
      in

      let* () =
        Lwt.pick
          [
            (* We don't expect any message from this websocket's socket
                   client, we can consider that the connexion was aborted if
                   this promise resolves. We should really use Sever Sent Events
                   here, but didn't figure out how one can listen to the
                   connection closing with those... TODO *)
            Dream.receive websocket |> Lwt.map ignore;
            pinger ();
            (let* () =
               let messages =
                 Jsont_bytesrw.encode_string Messages.Comment.update_jsont
                   { Messages.Comment.action = New; values = initial_messages }
               in
               Result.map_or ~default:Lwt.return_unit (Dream.send websocket)
                 messages
             in
             Lwt_stream.iter_s
               (fun { Messages.Update.action; values } ->
                 let message =
                   let values = List.map ~f:(Comment.to_message user) values in
                   { Messages.Comment.action; values }
                 in
                 Jsont_bytesrw.encode_string Messages.Comment.update_jsont
                   message
                 |> Result.map_err (fun err ->
                        log.error (fun l ->
                            l "Failed to serialize message: %S" err))
                 |> Result.map_or ~default:Lwt.return_unit (fun mess ->
                        log.debug (fun l -> l "Sending message: %S" mess);
                        Dream.send websocket mess))
               messages_stream);
          ]
      in
      Comment.Publication.unsubscribe subscription;
      Dream.close_websocket websocket

let of_share_live request =
  with_auth_and_share request @@ fun user share ->
  let* comments = Dream.sql request (Comment.for_share share) in
  let messages = List.map ~f:(Comment.to_message user.id) comments in
  Lwt_result.ok
    (live_stream request user.id messages (Shared.Types.Share share))

let of_album_live request =
  with_auth_and_album request @@ fun user album ->
  let* comments = Dream.sql request (Comment.for_album album) in
  let messages = List.map ~f:(Comment.to_message (Registered user)) comments in
  Lwt_result.ok
    (live_stream request (Registered user) messages (Shared.Types.Album album))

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

let react config request album_or_share user () =
  Common.with_valid_csrf_header request @@ fun () ->
  let album, share =
    match album_or_share with
    | Shared.Types.Album album -> (album, None)
    | Share ({ Share.album; _ } as s) -> (album, Some s)
  in
  let* album, item =
    let+ item = Decode_params.item request () in
    (album, item)
  in
  let* emoji = Dream.body request |> Lwt_result.ok in
  if not (String.equal "\u{2764}\u{FE0F}" emoji) then
    (*TODO: handle more emojis*)
    Lwt_result.ok (Dream.empty `Bad_Request)
  else (
    log.info (fun l -> l "emoji: %s" emoji);
    let* _ =
      Model.Comment.update_reaction config request album share item user emoji
    in
    Lwt_result.ok (Dream.empty `OK))

let react_from_album config request =
  with_auth_and_album request @@ fun user album ->
  react config request (Album album) { id = Registered user } ()

let react_from_share config request =
  with_auth_and_share request @@ fun user share ->
  react config request (Share share) user ()
