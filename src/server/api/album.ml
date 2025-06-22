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
      let owner = Some account.id in
      let deterministic = Option.is_some config.seed in
      let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
      match%lwt
        Dream.sql request
          (Album.insert ~uuid ~name ~owner ~is_local:false ~description)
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
  let stream_file ~temp_dir item_uuid =
    (* TODO enforce max file size and user quota *)
    let temp_file = Fpath.(temp_dir / Utils.Uuid.to_string item_uuid) in
    let temp_file_str = Fpath.to_string temp_file in
    Lwt_io.with_file ~mode:Output
      ~flags:[ O_WRONLY; O_CREAT; O_TRUNC; O_NONBLOCK ]
      ~perm:0o600 temp_file_str (fun file ->
        let stream = Lwt_stream.from (fun () -> Dream.upload_part request) in
        let* () = Lwt_stream.iter_s (Lwt_io.write file) stream in
        if Utils.Mime.is_jpeg temp_file_str then Lwt.return (Some temp_file)
        else begin
          let+ () = Lwt_unix.unlink temp_file_str in
          None
        end)
  in
  let* temp_dir = Config.temp_dir in
  let rec get_images () =
    match%lwt Dream.upload request with
    | Some (_form_field_name, Some filename, headers) ->
        let is_image =
          List.assoc_opt ~eq:String.equal "Content-Type" headers
          |> Option.map_or ~default:false (String.equal "image/jpeg")
        in
        log.info (fun log -> log "is_image: %b" is_image);
        if is_image then
          let deterministic = Config.is_deterministic config in
          let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
          let* temp_file = stream_file ~temp_dir uuid in
          match temp_file with
          | None -> get_images ()
          | Some temp_file ->
              let original_name =
                Filename.basename filename |> Filename.remove_extension
                |> Utils.sanitize_filename
              in
              let* img =
                let* metadata = Files.Process.get_metadata temp_file in
                Dream.sql request
                @@ Model.Image.create_placeholder ~uuid ~original_name ~user
                     ~album metadata
                |> Utils.Error_handling.lwt_log_caqti_error log
              in
              let () =
                match img with
                | Error _ -> ()
                | Ok ({ id; _ } as img) ->
                    let dest_dir = Files.Paths.Managed.item ~config img () in
                    Files.Process_queue.push (Initial_processing id) (fun () ->
                        let* img =
                          Files.Process.on_upload ~config temp_file dest_dir img
                        in
                        let+ _ =
                          Dream.sql request (fun db ->
                              Schemas.Image.update db img)
                          |> Utils.Error_handling.lwt_log_caqti_error log
                        in
                        ())
              in
              get_images ()
        else Dream.empty `Bad_Request
    | Some _ -> Dream.empty `Bad_Request
    | None ->
        let album_route = album_route album in
        Dream.redirect ~status:`See_Other request album_route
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
