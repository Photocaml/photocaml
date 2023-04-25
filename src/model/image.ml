let log = Dream.sub_log "photocaml.model.image"

type source = {
  name : string;  (** name of the file without the extension *)
  path : Fpath.t;
  path_in_library : Fpath.t;
  st_size : int;
  st_mtime : float;
  st_ctime : float;
}

type t = { key : string; source : source; metadata : Metadata.t }
type images = t list

module Schema = struct
  let table =
    {| CREATE TABLE items (
      key VARCHAR(255) UNIQUE PRIMARY KEY,
      name VARCHAR(255),
      source_path VARCHAR(255),
      path_in_library VARCHAR(255),
      st_size INT,
      st_mtime FLOAT,
      st_ctime FLOAT,
      metadata BLOB) |}

  let table_v2 =
    {| CREATE TABLE items_v2 (
      id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
      key VARCHAR(255) UNIQUE,
      name VARCHAR(255),
      source_path VARCHAR(255),
      path_in_library VARCHAR(255),
      st_size INT,
      st_mtime FLOAT,
      st_ctime FLOAT,
      metadata BLOB) |}

  let move_to_v2 = {| INSERT INTO items_v2 SELECT * FROM items; |}

  let remove_v1 =
    {| DROP TABLE items;
      ALTER TABLE items_v2 RENAME TO items |}

  let migrations = [| [| [ table ] |] |]
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode
        {
          key;
          source = { name; path; path_in_library; st_size; st_mtime; st_ctime };
          metadata;
        } =
      let metadata = Marshal.to_string metadata [] in
      Ok
        ( key,
          name,
          (path, path_in_library, st_size, (st_mtime, st_ctime, metadata)) )
    in
    let decode
        ( key,
          name,
          (path, path_in_library, st_size, (st_mtime, st_ctime, metadata)) ) =
      let metadata = Marshal.from_string metadata 0 in
      Ok
        {
          key;
          source = { name; path; path_in_library; st_size; st_mtime; st_ctime };
          metadata;
        }
    in
    let rep =
      tup3 string string (tup4 fpath fpath int (tup3 float float octets))
    in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->. unit) @@ "INSERT INTO items VALUES (?,?,?,?,?,?,?,?)"

  let select_by_path =
    (fpath ->? caqti_type) @@ "SELECT * FROM items WHERE path_in_library IS ?"

  let select_by_key =
    (string ->! caqti_type) @@ "SELECT * FROM items WHERE key IS ?"

  let select_all = (unit ->* caqti_type) @@ "SELECT * FROM items"

  let images_of_share =
    (string ->* caqti_type)
    @@ "SELECT items.* FROM shares\n\
       \    INNER JOIN images_of_album ON images_of_album.album_id = \
        shares.album_id\n\
       \    INNER JOIN items ON items.key = images_of_album.image_key\n\
       \    WHERE shares.key IS ?"

  let is_image_of_share =
    (tup2 string string ->! bool)
    @@ {|
        SELECT EXISTS(
          SELECT 1
            FROM images_of_album
          INNER JOIN albums ON albums.id = images_of_album.album_id
          INNER JOIN shares ON shares.album_id = albums.id
            WHERE images_of_album.image_key IS ?
              AND shares.key IS ?)|}
end

let images_of_share (module Db : Caqti_lwt.CONNECTION) ~key =
  Db.collect_list Query.images_of_share key

let is_image_of_share ~image_key (share : Share.t)
    (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.is_image_of_share (image_key, share.key)

let size t =
  match t.metadata.angle with
  | D0 | D180 -> (t.metadata.width, t.metadata.height)
  | D90 | D270 -> (t.metadata.height, t.metadata.width)

let path_to_file ~(config : Config.t) t =
  Fpath.append config.library_folder t.path_in_library

let make_source ~(config : Config.t) ~path (stats : Unix.stats) =
  let name = Fpath.(rem_ext path |> basename) in
  let path_in_library = Config.path_in_library ~config path in
  {
    name;
    path;
    path_in_library;
    st_size = stats.st_size;
    st_mtime = stats.st_mtime;
    st_ctime = stats.st_ctime;
  }

let in_db (module DB : Caqti_lwt.CONNECTION) source =
  DB.find_opt Query.select_by_path source.path_in_library

let add_image_to_album (module Db : Caqti_lwt.CONNECTION) image =
  log.debug (fun log ->
      log "Image.path_in_data = %S"
      @@ Fpath.to_string image.source.path_in_library);
  let album_path_in_library = Fpath.parent image.source.path_in_library in
  log.debug (fun log ->
      log "Image.path_in_data = %a\nAlbum.path_inlibrary = %a" Fpath.pp
        image.source.path_in_library Fpath.pp album_path_in_library);
  let open Lwt_result.Syntax in
  let* album = Db.find_opt Album.Query.select_by_path album_path_in_library in
  match album with
  | Some album ->
      log.debug (fun log -> log "Found album");
      Images_of_album.(
        Db.exec Query.insert
          { album_id = album.Album.id; image_key = image.key })
  | None ->
      log.debug (fun log ->
          log "Not found album %S" @@ Fpath.to_string album_path_in_library);
      Lwt_result.return ()

let make ~config ~get_metadata pool source =
  let open Lwt.Syntax in
  let* img =
    Caqti_lwt.Pool.use
      (fun (module Db : Caqti_lwt.CONNECTION) ->
        Db.find_opt Query.select_by_path source.path_in_library)
      pool
  in
  match img with
  | Ok (Some t) ->
      log.debug (fun log -> log "Image already in db\n");
      Lwt.return t
  | Ok None ->
      log.debug (fun log -> log "Image not yet in db\n");
      let* metadata = get_metadata source.path in
      let key = Utils.Uuid.new_random_uuid_v4 () in
      let img = { key; source; metadata } in
      let%lwt res =
        Caqti_lwt.Pool.use
          (fun (module Db : Caqti_lwt.CONNECTION) ->
            let open Lwt_result.Syntax in
            let* () = Db.exec Query.insert img in
            add_image_to_album (module Db) img)
          pool
      in
      res
      |> Result.iter_err (fun err ->
             log.debug (fun log -> log "Error: %a" Caqti_error.pp err);
             raise @@ Caqti_error.Exn err);
      Lwt.return img
  | Error err -> raise @@ Caqti_error.Exn err
