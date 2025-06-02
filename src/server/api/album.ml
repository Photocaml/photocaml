open Model

let log = Config.sub_log "photocaml.api.album"

let create ~(config : Config.t) request =
  Session.handle_with_user_if_authorized request (Model.Rights.Albums `Edit)
  @@ fun (Registered_user account) ->
  match%lwt Dream.form request with
  | `Ok [ ("f_album_name", name) ] -> (
      let description = "" in
      let owner = account.id in
      let deterministic = Option.is_some config.seed in
      let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
      match%lwt
        Dream.sql request (Album.insert ~uuid ~name ~owner ~description)
      with
      | Ok { uuid; _ } ->
          let uuid = Utils.Uuid.to_string uuid in
          let album_route = Format.sprintf "/album/%s" uuid in
          Dream.redirect ~status:`See_Other request album_route
      | Error _ -> Dream.empty `Bad_Request)
  | _ -> Dream.empty `Bad_Request

let upload_image ~config request user _album =
  let open Lwt.Syntax in
  let rec iter_on_chunks ~f () =
    match%lwt Dream.upload_part request with
    | Some s ->
        f s;
        iter_on_chunks ~f ()
    | None -> Lwt.return_unit
  in
  let get_part ?(size = 10_000_000) =
    let buf = Buffer.create size in
    fun () ->
      let f = Buffer.add_string buf in
      let+ () = iter_on_chunks ~f () in
      Buffer.contents buf
  in
  let stream_file ~temp_dir user item_uuid =
    (* TODO enforce max file size and user quota *)
    let temp_file = Fpath.(temp_dir / Utils.Uuid.to_string item_uuid) in
    let temp_file_str = Fpath.to_string temp_file in
    Lwt_io.with_file ~mode:Output
      ~flags:[ O_WRONLY; O_CREAT; O_TRUNC; O_NONBLOCK ]
      ~perm:0o600 temp_file_str (fun file ->
        let stream = Lwt_stream.from (fun () -> Dream.upload_part request) in
        let+ () = Lwt_stream.iter_s (Lwt_io.write file) stream in
        if Utils.Mime.is_jpeg temp_file_str then
          let dest_dir = Files.Paths.Managed.item ~config user ~item_uuid in
          Files.Process_queue.push item_uuid
            (Files.Process.on_upload ~config temp_file dest_dir))
  in
  let* temp_dir = Config.temp_dir in
  let rec get_images () =
    match%lwt Dream.upload request with
    | Some (_form_field_name, _filename, headers) ->
        let is_image =
          List.assoc_opt ~eq:String.equal "Content-Type" headers
          |> Option.map_or ~default:false (String.equal "image/jpeg")
        in
        log.info (fun log -> log "is_image: %b" is_image);
        if is_image then
          let deterministic = Config.is_deterministic config in
          let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
          let* () = stream_file ~temp_dir user uuid in
          get_images ()
        else Dream.empty `Bad_Request
    | None -> Dream.empty `OK
  in
  (* The token should be the first part *)
  match%lwt Dream.upload request with
  | Some (Some "dream.csrf", None, _headers) -> begin
      let* token = get_part () in
      log.info (fun log -> log "Received token %s" token);
      match%lwt Dream.verify_csrf_token request token with
      | `Ok -> get_images ()
      | _ -> Dream.empty `Unauthorized
    end
  | _ -> Dream.empty `Unauthorized
