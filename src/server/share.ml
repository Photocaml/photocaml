open Import

let log = Config.sub_log "photocaml.share"

let handler ~config (request : Dream.request) =
  let share_key =
    Dream.param request "sharing_key"
    |> Uuidm.of_string
    |> Option.get_exn_or "should be a correct uuid"
  in
  let item_key = Option.wrap (Dream.param request) "item_key" in

  match%lwt Dream.sql request (Model.Share.of_key ~share_key) with
  | Ok (Some share) -> (
      (* We add the share key to the session *)
      let key = Utils.Uuid.to_string share_key in
      log.debug (fun log -> log "Adding share key to session %s" key);
      let session = Session.of_request request in
      let%lwt () = Session.add_share session ~share_key:key in
      match%lwt
        Dream.sql request @@ Model.Image.images_of_share ~key:share_key
      with
      | Ok images ->
          log.info (fun log ->
              log "Found images: %S"
              @@ String.concat ~sep:"; "
                   (List.map ~f:(fun i -> i.Model.Image.source.filename) images));

          (* todo: we want to:
              - fetch all the comments for an "album" or set of shared items
              - provide to client for static view
              - client use that to show all comments and specific item comments
              (- or client still fetched item comments separatly ?)
              - client also sets a websocket connection to watch for updates of
                the comments and refetch accordingly *)
          let%lwt all_comments =
            match%lwt
              Dream.sql request @@ Model.Comment.for_share ~share_key
            with
            | Ok res -> Lwt.return res
            | Error _ -> Lwt.return []
          in

          (* todo: seems like a bad use of a "context", better store the session itself  *)
          let context = Config.Context.make ~share_key:key config in
          Views.Album.show_images ~context ?item_key ~is_share:true
            ~all_comments request share.album images
      | Error err ->
          log.error (fun log -> log "Oups: %a" Caqti_error.pp err);
          Dream.not_found request)
  | _ -> Dream.not_found request

(* let session inner_handler (request : Dream.request) =
   match Dream.session_field request "user" |> Option.map User.decode with
   | Some (Anonymous username) ->
   | None -> inner_handler request *)
