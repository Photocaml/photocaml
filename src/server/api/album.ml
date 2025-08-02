open Model

let log = Config.sub_log "photocaml.api.album"

let album_route (album : Album.t) =
  let uuid = Utils.Uuid.to_string album.uuid in
  Format.sprintf "/album/%s" uuid

let create ~(config : Config.t) request =
  Session.handle_with_authorized_user_exn request (Model.Rights.Albums `Edit)
  @@ fun (Registered_user account) ->
  match%lwt Dream.form request with
  | `Ok [ ("f_album_name", name) ] -> (
      let description = "" in
      let deterministic = Option.is_some config.seed in
      let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
      match%lwt
        Dream.sql request
          (Album.insert ~uuid ~name ~owner:account.id ~is_local:false
             ~device_id:None ~description)
      with
      | Ok album ->
          let open Lwt.Syntax in
          let key = Utils.Uuid.new_random_uuid_v4 () in
          let* _ = Dream.sql request (Share.insert ~key ~album) in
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
      log.info (fun log -> log "Received token %s" token);
      match%lwt Dream.verify_csrf_token request token with
      | `Ok -> get_images ()
      | _ -> Dream.empty `Unauthorized
    end
  | _ -> Dream.empty `Unauthorized
