open Schemas.Album

let log = Config.sub_log "photocaml.model.album"
let validate_album_name name = not (String.is_empty name)

let insert ?owner ?path ?path_in_library ~name ~description db =
  if validate_album_name name then
    insert db ~owner ~name ~description ~path ~path_in_library
  else Lwt_result.fail `Invalid_name

let make ~(config : Config.t) db ?(description = "") path =
  let open Lwt.Syntax in
  let path_in_library = Config.path_in_library ~config path in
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
      insert db ~name ~description ~path ~path_in_library
      |> Lwt_result.map Option.some
  | Error err -> raise @@ Caqti_error.Exn err
