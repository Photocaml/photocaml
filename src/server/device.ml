(* Device endpoints are meant for use by photocaml synchronization apps *)

let log = Config.sub_log "photocaml.api.device"

let with_device_info request f =
  let open Lwt.Syntax in
  match%lwt Dream.upload request with
  | Some (Some "device_name", None, _headers) -> (
      let* device_name = Api.Common.Multipart.get_current_part request in
      match%lwt Dream.upload request with
      | Some (Some "device_id", None, _headers) ->
          let* device_id = Api.Common.Multipart.get_current_part request in
          log.info (fun l ->
              l "Device name: %S and id: %s" device_name device_id);
          Option.map_or ~default:(Dream.empty `Bad_Request) (f ~device_name)
            (Uuidm.of_string device_id)
      | _ -> Dream.empty `Bad_Request)
  | _ -> Dream.empty `Bad_Request

let with_file request f =
  match%lwt Dream.upload request with
  | Some (_, Some filename, headers) -> f ~filename headers
  | _ -> Dream.empty `Bad_Request

let handle_upload ~config user album request =
  let open Lwt.Syntax in
  let* temp_dir = Config.temp_dir in
  Api.Common.Multipart.get_images ~config ~temp_dir ~dedup_strategy:Skip user
    album request

let get_or_create_device_album config request owner ~device_name ~device_id =
  match%lwt
    Dream.sql request (Model.Album.find_device_album ~device_id owner)
  with
  | Ok (Some album) ->
      log.info (fun log ->
          log "Found existing device album %S (%a)" device_name Utils.Uuid.pp
            album.uuid);
      Lwt_result.return album
  | _ ->
      (* There might already be an album for the same device name and user. It
         is sometimes preferable to reuse it. For example, if a user reinstalled
         the application and a new device id was generated. That user probably
         wants to continue uploading to the same album. Ideally this should be
         an option of the client. *)
      begin
        match%lwt
          Dream.sql request
            (Model.Album.find_device_albums_by_name ~device_name owner)
        with
        | Ok (album :: _) ->
            log.info (fun log -> log "Reusing album %S" album.name);
            Dream.sql request (Model.Album.update_device_id ~device_id album)
            |> Lwt_result.map (fun () -> album)
        | _ ->
            log.info (fun log -> log "Create new device album %S" device_name);
            Dream.sql request
              (Model.Album.create_device_album config ~device_name ~device_id
                 owner)
      end

(*
let headers =
  List.map ~f:(fun (name, value) -> name ^ "=" ^ value) headers
  |> String.concat ~sep:"; "
in
log "Headers: %S" headers);
*)
let upload ~config request =
  Session.handle_with_authorized_user_exn request
    (Model.Rights.Device_upload ())
  @@ fun (Registered_user user) ->
  match%lwt Api.Common.check_csrf_header request with
  | `Ok -> (
      (* The device name should be the first part *)
      with_device_info request
      @@ fun ~device_name device_id ->
      let open Lwt.Syntax in
      let* album =
        get_or_create_device_album config request user ~device_name ~device_id
      in
      match album with
      | Error _ ->
          log.error (fun log -> log "Failed to find or create device album");
          Dream.empty `Internal_Server_Error
      | Ok album ->
          (* TODO prevent duplicates ! *)
          let* status = handle_upload ~config user album request in
          Dream.empty status)
  | _ -> Dream.empty `Unauthorized
