open Import
open Lwt.Syntax

let log = Config.sub_log "photocaml.album"

let show ~config request ({ Model.Album.id = album_id; _ } as album) =
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Read))
  @@ fun (Registered_user _) ->
  match%lwt
    Dream.sql request @@ Model.Image.images_of_album ~album_id
    |> Utils.Error_handling.lwt_log_caqti_error log
  with
  | Ok images ->
      let* all_comments =
        let+ result =
          Dream.sql request (Model.Comment.for_album ~album_id:album.id)
        in
        Result.get_exn result
      in
      let* shares = Dream.sql request (Model.Share.with_album ~album) in
      let share_key =
        match shares with
        | Ok (s :: _) -> s.key |> Utils.Uuid.to_string
        | _ -> ""
      in
      let context =
        (* todo: why are we doing that ? *)
        Config.Context.make ~share_key config
      in
      Views.Album.show_images ~context ~all_comments ~is_share:false request
        album images
  | _ -> Dream.empty `Internal_Server_Error

let add_image ~config request album =
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Albums.Add_image.html config request user album
  |> Lwt_result.get_or_s ~default:(Dream.empty `Internal_Server_Error)

let upload_image ~config:_ request album =
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Edit))
  @@ fun (Registered_user user) -> Albums.Upload_image.html request user album

let upload_image_api ~config request album =
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Api.Album.upload_image ~config request user album

let show = Api.Album.with_album ~f:show
let add_image = Api.Album.with_album ~f:add_image
let upload_image = Api.Album.with_album ~f:upload_image
let upload_image_api = Api.Album.with_album ~f:upload_image_api
