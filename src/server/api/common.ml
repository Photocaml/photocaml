module Account = Model.Account
module Album = Model.Album
module User = Model.User
module Image = Model.Image
open Result.Infix
module Log = (val Config.sub_log "photocaml.api.common")

module Multipart = struct
  let stream_file ~temp_dir item_uuid source =
    let open Flux in
    let temp_file = Fpath.(temp_dir / Uuidm.to_string item_uuid) in
    let filename = Fpath.to_string temp_file in
    (* TODO error handling ? *)
    let () = Stream.into (Sink.file ~filename) source in
    if Utils.Mime.is_jpeg filename then Some temp_file
    else
      let () = Unix.unlink filename in
      None

  (* TODO implement other deduplication strategies *)
  type dedup_strategy =
    | Skip
        (** Images with the same filename as another one in the labum won't be
            streamed at all. *)

  let get_image context ~temp_dir ~dedup_strategy (user : Account.t)
      (album : Model.Album.t) (part, src) =
    let config = Context.config context in
    let fn = Vif.Multipart_form.filename part in
    let mime = Vif.Multipart_form.mime part in
    match (fn, mime) with
    | Some filename, Some "image/jpeg" when not (String.is_empty filename) -> (
        Log.debug (fun l -> l "Receiving image %S" filename);
        let original_name =
          Filename.basename filename |> Filename.remove_extension
          |> Utils.sanitize_filename |> Printf.sprintf "%s.jpg"
        in
        let* existing_image_with_same_name =
          (* TODO ideally we would identify dups by their sizes or hash *)
          Context.sql context
            (Model.Image.exists_in_primary_album ~name:original_name
               ~album_id:album.id)
        in
        if existing_image_with_same_name && Equal.poly dedup_strategy Skip then begin
          Log.info (fun l -> l "Skipping duplicate %S" original_name);
          Ok ()
        end
        else
          let deterministic = Config.is_deterministic config in
          let uuid = Uuidm.new_random_uuid_v7 ~deterministic () in
          match stream_file ~temp_dir uuid src with
          | None -> Error `Bad_Request
          | Some temp_file -> (
              let img =
                let metadata = Model.Metadata.read temp_file in
                match metadata with
                | Error _ ->
                    Log.err (fun l ->
                        l "Could not process metadata for file %a" Fpath.pp
                          temp_file);

                    Error `Cannot_read_metadata
                | Ok metadata ->
                    let initial_file_hash = Model.Image.hash temp_file in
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
                    let stats = Miounix.stat temp_file in
                    (* TODO refactor by using make source ? *)
                    Context.sql context
                    @@ Model.Image.create_placeholder ~uuid ~original_name ~user
                         ~album ~path_in_library ~initial_file_hash
                         ~initial_file_size:stats.st_size metadata
                    |> Utils.Error_handling.log_caqti_error (module Log)
              in
              match img with
              | Error _ ->
                  Miounix.unlink temp_file;
                  (* TODO error handling *)
                  Error `Bad_Request
              | Ok ({ id; _ } as img) ->
                  Files.Process_queue.push (Initial_processing id) (fun () ->
                      Log.debug (fun l ->
                          l "Processing img %S" img.source.filename);
                      let img = Files.Process.on_upload ~config temp_file img in
                      Log.debug (fun l ->
                          l "Updating DB for img %S" img.source.filename);
                      let _ =
                        (* TODO FIXME should this query fail after the
                             [request] has been handled log will not show *)
                        Context.sql context (fun db ->
                            Schemas.Item.update db img)
                        |> Utils.Error_handling.log_caqti_error (module Log)
                      in
                      Log.debug (fun l ->
                          l "Finished processing img %S" img.source.filename);
                      ());
                  Ok ()))
    | _ -> Error `Bad_Request

  (* TODO review error handling *)
  let get_images context ~temp_dir ~dedup_strategy user album images =
    let rec aux ~drain status = function
      | [] -> status
      | (_, src) :: tl when drain ->
          Flux.Stream.drain src;
          aux ~drain status tl
      | img :: tl -> (
          match get_image context ~temp_dir ~dedup_strategy user album img with
          | Ok () -> aux ~drain `OK tl
          | Error _ -> aux ~drain:true `Bad_request tl)
    in
    aux ~drain:false `OK images
end
