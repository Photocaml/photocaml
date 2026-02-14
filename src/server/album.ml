open Model
open Vif
open Result.Infix

let log = Config.sub_log "photocaml.album"

let show context request ({ Album.id = album_id; _ } as album) =
  Session.handle_with_authorized_user_exn context request
    (Rights.Album (album, `Read))
  @@ fun (Registered_user _) ->
  match
    Context.sql context @@ Image.images_of_album ~album_id
    |> Utils.Error_handling.log_caqti_error log
  with
  | Ok images ->
      let all_comments =
        let result = Context.sql context (Comment.for_album album) in
        Result.get_exn result
      in
      Views.Album.show_images context ~all_comments request (Album album) images
  | _ -> Vivif.empty_response `Internal_server_error

let upload_image context request album =
  Session.handle_with_authorized_user_exn context request
    (Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Albums.Upload_image.html context request user album

let upload_image_api context request album =
  Session.handle_with_authorized_user_exn context request
    (Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Api.Album.upload_image context request user album

let show album_uuid context request =
  Api.Album.with_album context ~album_uuid (show context request)

let get_selected_images request =
  let open Flux in
  let get_uuid (part, src) =
    match Multipart_form.name part with
    | Some "img" ->
        let value = Stream.into Sink.string (Stream.from src) in
        Uuidm.of_string value
    | _ ->
        (* From the doc: It is important to drain the parts that we are not
           familiar with. *)
        Stream.(drain (from src));
        None
  in
  let+ form_stream = Vif.Request.of_multipart_form request in
  let fields = Stream.filter_map get_uuid form_stream in
  Stream.into Sink.list fields

let add_images album_uuid context request =
  Api.Album.with_album context ~album_uuid (fun album ->
      match get_selected_images request with
      | Ok images -> Api.Album.add_images_to_album context request album images
      | _ -> Vivif.empty_response `Bad_request)

let add_images_form context request album ~offset ~already_selected_images =
  Session.handle_with_authorized_user_exn context request
    (Rights.Album (album, `Edit))
  @@ fun (Registered_user user) ->
  Result.get_or ~default:(Vivif.empty_response `Internal_server_error)
  @@ Albums.Add_image.html context request ~offset user album
       ~already_selected_images

let add_images_form album_uuid context ~offset ~already_selected_images request
    =
  Api.Album.with_album context ~album_uuid
    (add_images_form context request ~offset ~already_selected_images)

let add_images_form_next album_uuid offset context request =
  Int.of_string offset
  |> Option.map_or ~default:(Vivif.empty_response `Bad_request) @@ fun offset ->
     get_selected_images request
     |> Result.map_or ~default:(Vivif.empty_response `Bad_request)
          (fun already_selected_images ->
            add_images_form album_uuid context request ~offset
              ~already_selected_images)

let upload_image context request =
  Api.Album.with_album context (upload_image context request)

let upload_image_api context request =
  Api.Album.with_album context (upload_image_api context request)

type share_form = { csrf_token : string; name : string }

let share_form =
  let open Multipart_form in
  let fn csrf_token name = { csrf_token; name } in
  record fn |+ field "csrf_token" string |+ field "username" string |> sealr

let new_share album_uuid context request =
  match Api.Decode_params.album context album_uuid with
  | Error _ -> Vivif.empty_response `Bad_request
  | Ok album -> (
      Session.handle_with_authorized_user_exn context request
        (Rights.Album (album, `Edit))
      @@ fun (Registered_user _user) ->
      match Request.of_multipart_form request with
      | Ok { csrf_token; name } -> (
          match Csrf.verify_token context csrf_token with
          | Error _ -> Vivif.empty_response `Bad_request
          | Ok () ->
              let name = if String.is_empty name then None else Some name in
              let key = Uuidm.new_random_uuid_v4 () in
              begin match
                Context.sql context (Share.insert ~key ~name ~album)
              with
              | Ok _ ->
                  let key = Uuidm.to_string key in
                  let open Response.Syntax in
                  let* () = Response.empty in
                  Response.redirect_to ~with_get:true request
                    Uri.(rel / "share" / key /? nil)
              | Error _ -> Vivif.empty_response `Internal_server_error
              end)
      | _ -> Vivif.empty_response `Bad_request)
