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
          let album_route = Format.sprintf "/album/%s" uuid in
          Dream.redirect ~status:`See_Other request album_route
      | Error _ -> Dream.empty `Bad_Request)
  | _ -> Dream.empty `Bad_Request

let upload_image ~config:_ request _user _album =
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
  let stream_file ~filename =
    Lwt_io.with_file filename ~flags:[ O_WRONLY; O_CREAT; O_TRUNC; O_NONBLOCK ]
      ~perm:0o666 ~mode:Output (fun file ->
        let stream = Lwt_stream.from (fun () -> Dream.upload_part request) in
        Lwt_stream.iter_s (Lwt_io.write file) stream)
  in
  let rec get_images () =
    match%lwt Dream.upload request with
    | Some (name, filename, headers) ->
        let is_image =
          List.assoc_opt ~eq:String.equal "Content-Type" headers
          |> Option.map_or ~default:false (String.equal "image/jpeg")
        in
        log.info (fun log ->
            log "Pouet: %a %a"
              Format.(pp_print_option pp_print_string)
              name
              Format.(pp_print_option pp_print_string)
              filename);
        log.info (fun log ->
            log "Headers: %s"
              (String.concat ~sep:"; "
                 (List.map headers ~f:(fun (a, b) -> a ^ "=" ^ b))));

        log.info (fun log -> log "is_image: %b" is_image);
        if is_image then
          let* () = stream_file ~filename:"/tmp/b.jpeg" in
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
