open Import

let log = Config.sub_log "photocaml.share"

let handler_og config request =
  let open Lwt_result.Syntax in
  Lwt_result.get_or_s ~default:(Dream.empty `Not_Found)
  @@
  let () = log.error (fun log -> log "1") in
  let* share = Api.Decode_params.share request () in
  let () = log.error (fun log -> log "2") in
  let* item = Api.Decode_params.item request () in
  let () = log.error (fun log -> log "3") in
  let* is_item_of_share =
    Dream.sql request (Model.Image.is_image_of_share ~image_id:item.id share)
  in
  Lwt_result.ok
    begin
      if not is_item_of_share then Dream.empty `Unauthorized
      else
        let%lwt path = Files.Cache.get ~config item Full in
        Files.Store.from_filesystem (Fpath.to_string path)
    end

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
      let key = Uuidm.to_string share_key in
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
            Dream.sql request (Model.Comment.for_share share)
            |> Lwt_result.get_or_s ~default:(Lwt.return [])
          in
          Views.Album.show_images config ?item_key ~all_comments request
            (Share share) images
      | Error err ->
          log.error (fun log -> log "Oups: %a" Caqti_error.pp err);
          Dream.not_found request)
  | _ -> Dream.not_found request
