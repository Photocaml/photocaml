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

let get_selected_images request =
  let+ fields = Dream.form request in
  match fields with
  | `Ok fields ->
      Ok
        (List.fold_left ~init:[]
           ~f:(fun default -> function
             | "img", uuid ->
                 Option.map_or ~default (List.cons' default)
                   (Uuidm.of_string uuid)
             | _, _ -> default)
           fields)
  | _ -> Error ()

let add_images ~config request =
  Api.Album.with_album ~config request ~f:(fun ~config request album ->
      match%lwt get_selected_images request with
      | Ok images -> Api.Album.add_images_to_album ~config request album images
      | _ -> Dream.empty `Bad_Request)

let add_images_form ~config request album ~offset ~already_selected_images =
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Albums.Add_image.html config request ~offset user album
    ~already_selected_images
  |> Lwt_result.get_or_s ~default:(Dream.empty `Internal_Server_Error)

let add_images_form ~offset ~already_selected_images =
  Api.Album.with_album ~f:(add_images_form ~offset ~already_selected_images)

let add_images_form_next ~config request =
  Dream.param request "offset"
  |> Int.of_string
  |> Option.map_or ~default:(Dream.empty `Bad_Request) @@ fun offset ->
     let* result = get_selected_images request in
     Result.map_or ~default:(Dream.empty `Bad_Request)
       (fun already_selected_images ->
         add_images_form ~config request ~offset ~already_selected_images)
       result

let upload_image = Api.Album.with_album ~f:upload_image
let upload_image_api = Api.Album.with_album ~f:upload_image_api
