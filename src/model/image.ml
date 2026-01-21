open Schemas.Item
include Types.Item

let log = Config.sub_log "photocaml.model.image"

module Log = (val log)

(** An item [t] is "local" if its [primary_album] is local and has the same
    (local) owner as [t].*)
let is_local' (album : Album.t) ~(item_owner : Account.t) =
  album.is_local && Int.equal album.owner item_owner.id && item_owner.is_local

let is_local t =
  t.primary_album
  |> Option.map_or ~default:false @@ fun album ->
     is_local' album ~item_owner:t.owner

let size t =
  match t.metadata.angle with
  | D0 | D180 -> (t.metadata.width, t.metadata.height)
  | D90 | D270 -> (t.metadata.height, t.metadata.width)

let hash path =
  let open Lwt.Syntax in
  let+ hash =
    (* TODO Upgrade and use the ocaml bindings for xxhash ? *)
    Lwt_process.pread ("xxh3sum", [| "xxh3sum"; Fpath.to_string path |])
  in
  String.trim hash |> String.split_on_char ~by:' ' |> List.hd

let make_source ~(config : Config.t) ~path (stats : Unix.stats) =
  let open Lwt.Syntax in
  let filename = Fpath.(filename path) in
  let path_in_library = Some (Config.path_in_library ~config path) in
  let+ initial_file_hash = hash path in
  {
    filename;
    path_in_library;
    st_size = stats.st_size;
    st_mtime = stats.st_mtime;
    st_ctime = stats.st_ctime;
    initial_file_hash;
    initial_file_size = stats.st_size;
    deleted_on = None;
    marked_for_device_deletion_on = None;
  }

let add_image_to_album db album image =
  Schemas.Items_of_album.(
    insert db { album_id = album.Types.Album.id; item_id = image.id })

let add_local_image_to_album db image =
  let path_in_library =
    Option.get_exn_or "local files should have a  path in library"
      image.source.path_in_library
  in
  Log.debug (fun log ->
      log "Image.path_in_data = %S" @@ Fpath.to_string path_in_library);
  let album_path_in_library = Fpath.parent path_in_library in
  Log.debug (fun log ->
      log "Image.path_in_data = %a\nAlbum.path_inlibrary = %a" Fpath.pp
        path_in_library Fpath.pp album_path_in_library);
  let open Lwt_result.Syntax in
  let* album = Schemas.Album.find_by_path db album_path_in_library in
  match album with
  | Some album ->
      Log.debug (fun log -> log "Found album");
      add_image_to_album db album image |> Lwt_result.map ignore
  | None ->
      Log.debug (fun log ->
          log "Not found album %S" @@ Fpath.to_string album_path_in_library);
      Lwt_result.return ()

let for_local_path (config : Config.t) (owner : Account.t) (album : Album.t)
    path source db =
  let open Lwt.Syntax in
  let* img =
    Option.map_or ~default:(Lwt_result.return None)
      (fun path -> find_by_path db ~path)
      source.path_in_library
  in
  match img with
  | Ok (Some t) ->
      Log.debug (fun log -> log "Image already in db\n");
      Lwt_result.return t
  | Ok None -> (
      Log.debug (fun log -> log "Image not yet in db\n");
      let* metadata = Metadata.read path in
      match metadata with
      | Error _ -> Lwt_result.fail `No_metadata
      | Ok metadata ->
          let date_taken =
            let datetime =
              Metadata.date_time_original_f metadata
              |> Option.map Ptime.to_float_s
            in
            Option.get_or ~default:source.st_ctime datetime
          in
          let date_taken_offset =
            Option.get_or ~default:0 (Metadata.tz_offset metadata)
          in
          let deterministic = Option.is_some config.seed in
          let uuid = Uuidm.new_random_uuid_v7 ~deterministic () in
          let img =
            {
              id = None;
              owner_id = owner.id;
              primary_album_id = Some album.id;
              kind = Image;
              date_taken;
              date_taken_offset;
              title = source.filename;
              description = None;
              uuid;
              source;
              metadata;
            }
          in
          let open Lwt_result.Syntax in
          let* img =
            Utils.Error_handling.log_caqti_error log @@ insert db img
          in
          let+ () = add_local_image_to_album db img in
          img)
  | Error err -> raise @@ Caqti_error.Exn err

let dummy_path = Fpath.v "/dummy"

(** Used for images uploaded via the web interface which have not yet been
    processed *)
let create_placeholder ~uuid ~original_name ?album ~(user : Account.t)
    ~path_in_library ~initial_file_hash ~initial_file_size metadata db =
  let source =
    {
      filename = original_name;
      path_in_library;
      st_size = 0;
      st_mtime = 0.;
      st_ctime = 0.;
      initial_file_hash;
      initial_file_size;
      deleted_on = None;
      marked_for_device_deletion_on = None;
    }
  in
  let primary_album_id = Option.map (fun { Types.Album.id; _ } -> id) album in
  let owner_id = user.id in
  let date_taken =
    let datetime =
      Metadata.date_time_original_f metadata |> Option.map Ptime.to_float_s
    in
    Option.get_or ~default:source.st_ctime datetime
  in
  let date_taken_offset =
    Option.get_or ~default:0 (Metadata.tz_offset metadata)
  in
  let img =
    {
      id = None;
      owner_id;
      primary_album_id;
      kind = Image;
      date_taken;
      date_taken_offset;
      title = source.filename;
      description = None;
      uuid;
      source;
      metadata;
    }
  in
  let open Lwt_result.Syntax in
  let (module Db : Caqti_lwt.CONNECTION) = db in
  Db.with_transaction @@ fun () ->
  let* item = insert db img in
  let+ i =
    match album with
    | None -> Lwt_result.return (-1)
    | Some { Types.Album.id; _ } ->
        Log.info (fun l -> l "Inserting items_of_album %i %i" id item.id);
        Schemas.Items_of_album.(insert db { album_id = id; item_id = item.id })
  in
  Log.info (fun l -> l "New row: %i" i);
  item

let owned_by_user ?not_in ?limit (user : Account.t) db =
  let excluded_album = Option.map (fun { Album.id; _ } -> id) not_in in
  find_by_owner ~owner_id:user.id ?limit ?excluded_album db

let is_image_of_share = is_image_of_share
let images_of_share = images_of_share
let images_of_album = images_of_album
let find_by_id = find_by_id
let find_by_key = find_by_key
let find_by_key' = find_by_key'
let find_by_path = find_by_path
let exists_in_primary_album = image_exists_in_primary_album

let with_item request ~default uuid f =
  let open Lwt.Syntax in
  let* result = Dream.sql request (find_by_key ~uuid) in
  match result with Ok (Some item) -> f item | Error _ | Ok None -> default
