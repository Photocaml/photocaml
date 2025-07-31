module Account = Model.Account
module Album = Model.Album
module User = Model.User

let log = Config.sub_log "photocaml.api.common"

let get_token ~config:_ request =
  Dream.empty
    ~headers:[ ("X-CSRF-Token", Dream.csrf_token ~valid_for:1800. request) ]
    `OK

let check_csrf_header request =
  Dream.header request "X-CSRF-Token"
  |> Option.map_or ~default:(Lwt.return `Invalid)
       (Dream.verify_csrf_token request)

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

  let rec get_images ~config ~temp_dir (user : Account.t)
      (album : Model.Album.t) request =
    match%lwt Dream.upload request with
    | Some (_form_field_name, Some filename, headers) ->
        let is_image =
          List.assoc_opt ~eq:String.equal "Content-Type" headers
          |> Option.map_or ~default:false (String.equal "image/jpeg")
        in
        let _is_local =
          album.is_local && User.owns_album user album && user.is_local
        in
        log.info (fun log -> log "is_image: %b" is_image);
        if is_image then
          let deterministic = Config.is_deterministic config in
          let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
          let* temp_file = stream_file request ~temp_dir uuid in
          match temp_file with
          | None -> get_images ~config ~temp_dir user album request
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
                        log.debug (fun l ->
                            l "Processing img %S" img.source.name);
                        let* img =
                          Files.Process.on_upload ~config temp_file dest_dir img
                        in
                        log.debug (fun l ->
                            l "Updating DB for img %S" img.source.name);
                        let+ _ =
                          (* TODO FIXME should this query fail after the
                             [request] has been handled log will not be shown.
                             And the process in the queue will hang. *)
                          Dream.sql request (fun db ->
                              Schemas.Image.update db img)
                          |> Utils.Error_handling.lwt_log_caqti_error log
                        in
                        log.debug (fun l ->
                            l "Finished processing img %S" img.source.name);
                        ())
              in
              get_images ~config ~temp_dir user album request
        else Lwt.return `Bad_Request
    | Some _ -> Lwt.return `Bad_Request
    | None -> Lwt.return `OK
end
