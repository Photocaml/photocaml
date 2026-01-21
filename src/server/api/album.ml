open Model
module Log = (val Config.sub_log "photocaml.api.album")

let with_album (request : Dream.request) f =
  match%lwt Decode_params.album request () with
  | Error _ -> Dream.empty `Bad_Request
  | Ok album -> f album

let album_route (album : Album.t) =
  let uuid = Uuidm.to_string album.uuid in
  Format.sprintf "/album/%s" uuid

let create ~(config : Config.t) request =
  Session.handle_with_authorized_user_exn request (Model.Rights.Albums `Edit)
  @@ fun (Registered_user account) ->
  match%lwt Dream.form request with
  | `Ok [ ("f_album_name", name) ] -> (
      let description = None in
      let deterministic = Option.is_some config.seed in
      let uuid = Uuidm.new_random_uuid_v7 ~deterministic () in
      match%lwt
        Dream.sql request
          (Album.insert ~uuid ~name ~owner:account.id ~is_local:false
             ~parent_id:None ~device_id:None ~description)
      with
      | Ok album ->
          let open Lwt.Syntax in
          let key = Uuidm.new_random_uuid_v4 () in
          let* _ = Dream.sql request (Share.insert ~key ~name:None ~album) in
          let album_route = album_route album in
          Dream.redirect ~status:`See_Other request album_route
      | Error _ -> Dream.empty `Bad_Request)
  | _ -> Dream.empty `Bad_Request

let upload_image ~config request user album =
  let open Lwt.Syntax in
  let* temp_dir = Config.temp_dir in
  let get_images () =
    match%lwt
      Common.Multipart.get_images ~config ~temp_dir ~dedup_strategy:Skip user
        album request
    with
    | `OK ->
        let album_route = album_route album in
        Dream.redirect ~status:`See_Other request album_route
    | `Bad_Request -> Dream.empty `Bad_Request
  in
  (* The token should be the first part *)
  match%lwt Dream.upload request with
  | Some (Some "dream.csrf", None, _headers) -> begin
      let* token = Common.Multipart.get_current_part request in
      Log.info (fun log -> log "Received token %s" token);
      match%lwt Dream.verify_csrf_token request token with
      | `Ok -> get_images ()
      | _ -> Dream.empty `Unauthorized
    end
  | _ -> Dream.empty `Unauthorized

(* open Jsont_common *)

(* type add_images_to_album_parameters = Uuidm.t list [@@deriving jsont] *)

let add_images_to_album ~config:_ request album images_uuids =
  let open Lwt.Syntax in
  let* images =
    List.map images_uuids ~f:(fun uuid ->
        Dream.sql request (Image.find_by_key ~uuid))
    |> Lwt.all
    |> Lwt.map
         (List.fold_left
            ~f:(fun acc -> function Ok (Some img) -> img :: acc | _ -> acc)
            ~init:[])
  in
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Add_images images))
  @@ fun (Registered_user _user) ->
  let* result =
    Dream.sql request (fun (module Db : Caqti_lwt.CONNECTION) ->
        Db.with_transaction (fun () ->
            Lwt_list.fold_left_s
              (fun () image ->
                Image.add_image_to_album (module Db) album image
                |> Lwt.map ignore)
              () images
            |> Lwt_result.ok))
  in
  match result with
  | Ok () -> Dream.redirect ~status:`See_Other request @@ album_route album
  | _ -> Dream.empty `Internal_Server_Error

let update _config request (params : Shared.Endpoints.Album.Update.params) =
  with_album request @@ fun album ->
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Album (album, `Edit))
  @@ fun (Registered_user _account) ->
  Option.map_or ~default:(Dream.empty `OK)
    (fun item_uuid ->
      match Option.bind item_uuid Uuidm.of_string with
      | None -> Dream.empty `Bad_Request
      | Some item_uuid ->
          Dream.sql request (Model.Album.update_featured_item album ~item_uuid)
          |> Lwt_result.map (fun () -> Dream.empty `OK)
          |> Lwt_result.get_or ~default:(Dream.empty `Internal_Server_Error))
    params.featured_item
