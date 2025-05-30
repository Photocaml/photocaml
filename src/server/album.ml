open Import

let log = Config.sub_log "photocaml.album"

let handler ~config (request : Dream.request) =
  let uuid = Dream.param request "album_uuid" in
  match%lwt Dream.sql request (Model.Album.find_by_uuid ~uuid) with
  | Ok (Some ({ id = album_id; name; _ } as album)) -> (
      Session.handle_with_user_if_authorized request
        (Model.Rights.Album (album, `Read))
      @@ fun (Registered_user _) ->
      match%lwt Dream.sql request @@ Model.Image.images_of_album ~album_id with
      | Ok images ->
          let context =
            (* todo: why are we doing that ? *)
            Config.Context.make ~share_key:"" config
          in
          Views.Album.show_images ~context ~title:name ~all_comments:[] request
            images
      | _ -> Dream.empty `Internal_Server_Error)
  | _ -> Dream.not_found request
