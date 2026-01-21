module Account = Model.Account
module Album = Model.Album
module User = Model.User
module Image = Model.Image
module Log = (val Config.sub_log "photocaml.api.common")

let get_token ~config:_ request =
  Dream.empty
    ~headers:[ ("X-CSRF-Token", Dream.csrf_token ~valid_for:1800. request) ]
    `OK

let check_csrf_header request =
  Dream.header request "X-CSRF-Token"
  |> Option.map_or ~default:(Lwt.return `Invalid)
       (Dream.verify_csrf_token request)

let with_valid_csrf_header request f =
  match%lwt check_csrf_header request with
  | `Ok -> f ()
  | _ -> Lwt_result.ok (Dream.empty `Unauthorized)

let with_valid_csrf_header' request f =
  match%lwt check_csrf_header request with
  | `Ok -> f ()
  | _ -> Dream.empty `Unauthorized

module Multipart = struct
  open Lwt.Syntax

  let rec iter_on_chunks ~f request () =
    match%lwt Dream.upload_part request with
    | Some s ->
        f s;
        iter_on_chunks ~f request ()
    | None -> Lwt.return_unit

  let get_current_part ?(size = 10_000_000) =
    let buf = Buffer.create size in
    fun request ->
      let f = Buffer.add_string buf in
      let+ () = iter_on_chunks ~f request () in
      Buffer.contents buf

  let stream_file request ~temp_dir item_uuid =
    (* TODO enforce max file size and user quota *)
    let temp_file = Fpath.(temp_dir / Uuidm.to_string item_uuid) in
    let temp_file_str = Fpath.to_string temp_file in
    Lwt_io.with_file ~mode:Output
      ~flags:[ O_WRONLY; O_CREAT; O_TRUNC; O_NONBLOCK ]
      ~perm:0o600 temp_file_str (fun file ->
        let stream = Lwt_stream.from (fun () -> Dream.upload_part request) in
        let* () =
          Lwt_stream.iter_s (fun bytes -> Lwt_io.write file bytes) stream
        in
        if Utils.Mime.is_jpeg temp_file_str then Lwt.return (Some temp_file)
        else begin
          let+ () = Lwt_unix.unlink temp_file_str in
          None
        end)

  (* TODO implement other deduplication strategies *)
  type dedup_strategy =
    | Skip
        (** Images with the same filename as another one in the labum won't be
            streamed at all. *)

  let rec get_images ~config ~temp_dir ~dedup_strategy (user : Account.t)
      (album : Model.Album.t) request =
    let get_images () =
      get_images ~config ~temp_dir ~dedup_strategy user album request
    in
    match%lwt Dream.upload request with
    | Some (_form_field_name, Some filename, headers) -> (
        Log.debug (fun l -> l "Receiving image %S" filename);
        let is_image =
          List.assoc_opt ~eq:String.equal "Content-Type" headers
          |> Option.map_or ~default:false (String.equal "image/jpeg")
        in
        let original_name =
          Filename.basename filename |> Filename.remove_extension
          |> Utils.sanitize_filename |> Printf.sprintf "%s.jpg"
        in
        let* existing_image_with_same_name =
          (* TODO ideally we would identify dups by their sizes or hash *)
          Dream.sql request
            (Model.Image.exists_in_primary_album ~name:original_name
               ~album_id:album.id)
          |> Lwt.map (Result.get_or ~default:false)
        in
        if not is_image then Lwt.return `Bad_Request
        else if existing_image_with_same_name && Equal.poly dedup_strategy Skip
        then begin
          Log.info (fun l -> l "Skipping duplicate %S" original_name);
          Lwt.return `OK
        end
        else
          let deterministic = Config.is_deterministic config in
          let uuid = Uuidm.new_random_uuid_v7 ~deterministic () in
          let* temp_file = stream_file request ~temp_dir uuid in
          match temp_file with
          | None -> get_images ()
          | Some temp_file ->
              let* img =
                let* metadata = Model.Metadata.read temp_file in
                match metadata with
                | Error _ ->
                    Log.err (fun l ->
                        l "Could not process metadata for file %a" Fpath.pp
                          temp_file);

                    Lwt_result.fail `Cannot_read_metadata
                | Ok metadata ->
                    let* initial_file_hash = Model.Image.hash temp_file in
                    let path_in_library =
                      let item_owner = user in
                      if Image.is_local' album ~item_owner then
                        let item_dir =
                          Files.Paths.Local.item' ~config album ~item_owner
                        in
                        Some
                          (Fpath.(item_dir / original_name)
                          |> Config.path_in_library ~config)
                      else None
                    in
                    let* stats = Lwt_unix.stat (Fpath.to_string temp_file) in
                    (* TODO refactor by using make source ? *)
                    Dream.sql request
                    @@ Model.Image.create_placeholder ~uuid ~original_name ~user
                         ~album ~path_in_library ~initial_file_hash
                         ~initial_file_size:stats.st_size metadata
                    |> Utils.Error_handling.lwt_log_caqti_error log
              in
              let* () =
                match img with
                | Error _ -> Lwt_unix.unlink (Fpath.to_string temp_file)
                | Ok ({ id; _ } as img) ->
                    Lwt.return
                    @@ Files.Process_queue.push (Initial_processing id)
                         (fun () ->
                           Log.debug (fun l ->
                               l "Processing img %S" img.source.filename);
                           let* img =
                             Files.Process.on_upload ~config temp_file img
                           in
                           Log.debug (fun l ->
                               l "Updating DB for img %S" img.source.filename);
                           let+ _ =
                             (* TODO FIXME should this query fail after the
                             [request] has been handled log will not show *)
                             Dream.sql request (fun db ->
                                 Schemas.Item.update db img)
                             |> Utils.Error_handling.lwt_log_caqti_error log
                           in
                           Log.debug (fun l ->
                               l "Finished processing img %S"
                                 img.source.filename);
                           ())
              in
              get_images ())
    | Some _ -> Lwt.return `Bad_Request
    | None -> Lwt.return `OK
end
