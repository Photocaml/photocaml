open Schemas.Album
include Types.Album

let log = Config.sub_log "photocaml.model.album"

module Log = (val log)

let validate_album_name name =
  (* TODO we are better than that. *)
  (not (String.contains name '/'))
  && (not (String.contains name '.'))
  && (not (String.contains name '\\'))
  && not (String.is_empty name)

let insert ~owner ?path_in_library ~is_local ~parent_id ~device_id ~uuid ~name
    ~description db =
  if validate_album_name name then
    let kind = Primary in
    let featured_item_id = None in
    Utils.Error_handling.log_caqti_error log
    @@ insert db ~uuid ~owner ~is_local ~kind ~parent_id ~device_id ~name
         ~description ~featured_item_id ~path_in_library
  else (
    Log.info (fun log -> log "Invalid album name %S" name);
    Error `Invalid_name)

let find_by_uuid = find_by_uuid
let device_album_name ~device_name = Printf.sprintf "My %s" device_name

let find_device_album { Types.Device.id; _ } owner db =
  find_by_device_id_and_owner db ~device_id:id owner

let update_device_id { Types.Device.id; _ } album db =
  update_device_id ~device_id:id ~album_id:album.id db

let update_featured_item ~item_uuid album db =
  update_featured_item ~item_uuid ~album_id:album.id db

let find_device_albums_by_name { Types.Device.name; _ } (owner : Account.t) db =
  let name = device_album_name ~device_name:name in
  find_for_device_by_name_and_owner db ~name ~owner_id:owner.id

let create_device_album config { Types.Device.name; id } (owner : Account.t) db
    =
  let name = device_album_name ~device_name:name in
  let uuid =
    let deterministic = Config.is_deterministic config in
    Uuidm.new_random_uuid_v7 ~deterministic ()
  in
  let description = Some (Printf.sprintf "Photos from %s" name) in
  let device_id = Some id in
  (* TODO What if there is a local folder with that name already ? *)
  insert ~owner:owner.id ~is_local:owner.is_local ~parent_id:None ~device_id
    ~uuid ~name ~description db

let for_local_path ~(config : Config.t) (owner : Account.t) path db =
  let path_in_library = Config.path_in_library ~config path in
  Utils.Error_handling.log_caqti_error log
  @@
  let album = find_by_path db path_in_library in
  match album with
  | Ok (Some album) ->
      Log.info (fun log ->
          log "Album \"%a\" already in Db" Fpath.pp path_in_library);
      Ok album
  | Ok None ->
      Log.info (fun log -> log "Creating album %a" Fpath.pp path_in_library);
      let name = Fpath.basename path in
      let deterministic = Option.is_some config.seed in
      let uuid = Uuidm.new_random_uuid_v7 ~deterministic () in
      let open Result.Infix in
      let* album =
        insert db ~uuid ~owner:owner.id ~is_local:true ~parent_id:None
          ~device_id:None ~name ~description:None ~path_in_library
      in
      let key = Uuidm.new_random_uuid_v4 () in
      let+ () = Share.insert ~key ~name:None ~album db in
      album
  | Error err ->
      Log.err (fun log ->
          log "Cannot fetch album %a in Db" Fpath.pp path_in_library);
      raise @@ Caqti_error.Exn err
