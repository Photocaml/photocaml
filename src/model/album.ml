open Schemas.Album
include Types.Album

let log = Config.sub_log "photocaml.model.album"

let validate_album_name name =
  (* TODO we are better than that. *)
  (not (String.contains name '/'))
  && (not (String.contains name '.'))
  && (not (String.contains name '\\'))
  && not (String.is_empty name)

let insert ?owner ?path ?path_in_library ~uuid ~name ~description db =
  if validate_album_name name then
    Utils.Error_handling.lwt_log_caqti_error log
    @@ insert db ~uuid ~owner ~name ~description ~path ~path_in_library
  else (
    log.info (fun log -> log "Invalid album name %S" name);
    Lwt_result.fail `Invalid_name)

let find_by_uuid = find_by_uuid

let make ~(config : Config.t) db ?(description = "") path =
  let open Lwt.Syntax in
  let path_in_library = Config.path_in_library ~config path in
  Utils.Error_handling.lwt_log_caqti_error log
  @@
  let* album = find_by_path db path_in_library in
  match album with
  | Ok (Some _album) ->
      log.info (fun log -> log "Album already %a in Db" Fpath.pp path);
      Lwt_result.return None
  | Ok None ->
      log.info (fun log ->
          log "Creating album %a\nIn library: %a" Fpath.pp path Fpath.pp
            path_in_library);
      let name = Fpath.basename path in
      let deterministic = Option.is_some config.seed in
      let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
      insert db ~uuid ~name ~description ~path ~path_in_library
      |> Lwt_result.map Option.some
  | Error err -> raise @@ Caqti_error.Exn err
