open Import
open Lwt.Syntax
open Model

let log = Config.sub_log "photocaml.album"

let show config request ({ Album.id = album_id; _ } as album) =
  Session.handle_with_authorized_user_exn request (Rights.Album (album, `Read))
  @@ fun (Registered_user _) ->
  match%lwt
    Dream.sql request @@ Image.images_of_album ~album_id
    |> Utils.Error_handling.lwt_log_caqti_error log
  with
  | Ok images ->
      let* all_comments =
        let+ result = Dream.sql request (Comment.for_album album) in
        Result.get_exn result
      in
      Views.Album.show_images config ~all_comments request (Album album) images
  | _ -> Dream.empty `Internal_Server_Error

let upload_image ~config:_ request album =
  Session.handle_with_authorized_user_exn request (Rights.Album (album, `Edit))
  @@ fun (Registered_user user) -> Albums.Upload_image.html request user album

let upload_image_api ~config request album =
  Session.handle_with_authorized_user_exn request (Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Api.Album.upload_image ~config request user album

let show config request = Api.Album.with_album request (show config request)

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
  Api.Album.with_album request (fun album ->
      match%lwt get_selected_images request with
      | Ok images -> Api.Album.add_images_to_album ~config request album images
      | _ -> Dream.empty `Bad_Request)

let add_images_form ~config request album ~offset ~already_selected_images =
  Session.handle_with_authorized_user_exn request (Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Albums.Add_image.html config request ~offset user album
    ~already_selected_images
  |> Lwt_result.get_or_s ~default:(Dream.empty `Internal_Server_Error)

let add_images_form ~config ~offset ~already_selected_images request =
  Api.Album.with_album request
    (add_images_form ~config ~offset ~already_selected_images request)

let add_images_form_next ~config request =
  Dream.param request "offset"
  |> Int.of_string
  |> Option.map_or ~default:(Dream.empty `Bad_Request) @@ fun offset ->
     let* result = get_selected_images request in
     Result.map_or ~default:(Dream.empty `Bad_Request)
       (fun already_selected_images ->
         add_images_form ~config request ~offset ~already_selected_images)
       result

let upload_image ~config request =
  Api.Album.with_album request (upload_image ~config request)

let upload_image_api ~config request =
  Api.Album.with_album request (upload_image_api ~config request)

let new_share ~config:_ request =
  let* album = Api.Decode_params.album request () in
  album
  |> Result.map_or ~default:(Dream.empty `Bad_Request) @@ fun album ->
     Session.handle_with_authorized_user_exn request
       (Rights.Album (album, `Edit))
     @@ fun (Registered_user _user) ->
     match%lwt Dream.form request with
     | `Ok [ ("f_name", name) ] ->
         let name = if String.is_empty name then None else Some name in

         let key = Uuidm.new_random_uuid_v4 () in
         begin
           match%lwt Dream.sql request (Share.insert ~key ~name ~album) with
           | Ok _ ->
               Dream.redirect ~status:`See_Other request
               @@ Format.asprintf "/share/%a" Uuidm.pp key
           | Error _ -> Dream.empty `Internal_Server_Error
         end
     | _ -> Dream.empty `Bad_Request
