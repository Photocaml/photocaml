open Result.Infix
module Log = (val Config.sub_log "photocaml.share")

let handler_og ~share_key ~item_uuid context request =
  let config = Context.config context in
  let open Result.Infix in
  let* share = Api.Decode_params.share context share_key in
  let* item = Api.Decode_params.item context item_uuid in
  let+ is_item_of_share =
    Context.sql context (Model.Image.is_image_of_share ~image_id:item.id share)
  in
  begin if not is_item_of_share then Vivif.empty_response `Unauthorized
  else
    let path = Files.Cache.get ~config item Full in
    Files.Store.from_filesystem request path
  end

let handler ~share_key ~item_key context request _ =
  let share_key =
    share_key |> Uuidm.of_string |> Option.get_exn_or "should be a correct uuid"
  in
  match Context.sql context (Model.Share.of_key ~share_key) with
  | Ok (Some share) ->
      (* We add the share key to the session *)
      let key = Uuidm.to_string share_key in
      Log.debug (fun log -> log "Adding share key to session %s" key);
      let session = Context.session context in
      Result.get_lazy (fun _ -> Vivif.empty_response `Internal_server_error)
      @@
      let* () = Session.add_share context session ~share_key:key in
      let* images =
        Context.sql context @@ Model.Image.images_of_share ~key:share_key
      in
      Log.debug (fun log ->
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
      let+ all_comments = Context.sql context (Model.Comment.for_share share) in
      Views.Album.show_images context ?item_key ~all_comments request
        (Share share) images
  | _ -> Vivif.empty_response `Not_found
