let log = Config.sub_log "photocaml.model.image"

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

  let v2_type =
    Caqti_type.Std.(
      t9 (option int) string string fpath fpath int float float octets)

  let table_v3 =
    {| CREATE TABLE items_v3 (
      id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
      uuid BLOB UNIQUE NOT NULL,
      owner_id INTEGER,
      primary_album INTEGER,
      name VARCHAR(255),
      source_path VARCHAR(255),
      path_in_library VARCHAR(255) UNIQUE,
      st_size INT,
      st_mtime FLOAT,
      st_ctime FLOAT,
      initial_file_hash VARCHAR(255),
      initial_file_size INT,
      metadata BLOB) |}

  let v3_type =
    Caqti_type.Std.(
      t6 (option int) octets int (option int)
        (t8 string fpath (option fpath) int float float string int)
        octets)

  let to_v2 =
    let copy =
      Migration.Query {| INSERT INTO items_v2 SELECT rowid, * FROM items |}
    in
    Migration_utils.alter_table ~table_name:"items" ~temp_table_name:"items_v2"
      ~temp_table:table_v2 ~copy ()

  let to_v3 =
    let copy =
      Migration.Process
        (fun _ (module Db) ->
          let open Lwt_result.Syntax in
          let select =
            let open Caqti_type.Std in
            let open Caqti_request.Infix in
            (unit ->* v2_type) ~oneshot:true "SELECT * from items"
          in
          let* items = Db.collect_list select () in
          let insert =
            let open Caqti_type.Std in
            let open Caqti_request.Infix in
            t9 (option int) octets string fpath fpath int float float octets
            ->. unit
            @@ "INSERT INTO items_v3 VALUES \
                (?,?,?,NULL,NULL,?,?,?,?,?,0,NULL,?)"
          in
          Lwt_list.fold_left_s (fun _ item -> Db.exec insert item) (Ok ()) items)
    in
    Migration_utils.alter_table ~table_name:"items" ~temp_table_name:"items_v3"
      ~temp_table:table_v3 ~copy ()

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 1 Migration.Builder.(empty >>? to_v2)
      |> add 2
           Migration.Builder.(
             empty >>? to_v3
             >> {| CREATE INDEX items_key_index ON items(uuid) |}))
end

type t = {
  id : int option;
  uuid : Uuidm.t;
  owner_id : int;
  primary_album_id : int option;
  source : Types.Image.source;
  metadata : Types.Metadata.t;
}

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode
        {
          id;
          uuid;
          owner_id;
          primary_album_id;
          source =
            {
              name;
              path;
              path_in_library;
              st_size;
              st_mtime;
              st_ctime;
              initial_file_hash;
              initial_file_size;
            };
          metadata;
        } =
      let metadata = Marshal.to_string metadata [] in
      Ok
        ( id,
          Uuidm.to_binary_string uuid,
          owner_id,
          primary_album_id,
          ( name,
            path,
            path_in_library,
            st_size,
            st_mtime,
            st_ctime,
            initial_file_hash,
            initial_file_size ),
          metadata )
    in
    let decode
        ( id,
          uuid,
          owner_id,
          primary_album_id,
          ( name,
            path,
            path_in_library,
            st_size,
            st_mtime,
            st_ctime,
            initial_file_hash,
            initial_file_size ),
          metadata ) =
      let metadata = Marshal.from_string metadata 0 in
      let uuid =
        Uuidm.of_binary_string uuid
        |> Option.get_exn_or "Invalid UUID in database"
      in
      Ok
        {
          id;
          uuid;
          owner_id;
          primary_album_id;
          source =
            {
              name;
              path;
              path_in_library;
              st_size;
              st_mtime;
              st_ctime;
              initial_file_hash;
              initial_file_size;
            };
          metadata;
        }
    in
    custom ~encode ~decode Schema.v3_type

  let full = t3 caqti_type Account.t (option Album.t)

  let insert =
    (caqti_type ->! int)
    @@ "INSERT INTO items VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?) RETURNING items.id"

  let update =
    (caqti_type ->. unit)
    @@ "UPDATE items SET \
        (uuid,owner_id,primary_album,name,source_path,path_in_library,st_size,st_mtime,st_ctime,initial_file_hash,initial_file_size,metadata) \
        = ($2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) WHERE items.id = $1"

  let select_by_id =
    (int ->! full)
    @@ "SELECT items.*,accounts.*,albums.* FROM items \n\
       \  INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \  INNER JOIN albums ON albums.id = items.primary_album\n\
       \  WHERE items.id IS ?"

  let select_by_path =
    (fpath ->? full)
    @@ "SELECT items.*,accounts.*,albums.* FROM items \n\
       \  INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \  INNER JOIN albums ON albums.id = items.primary_album\n\
       \  WHERE items.path_in_library IS ?"

  let select_by_key =
    (octets ->! full)
    @@ "SELECT items.*,accounts.*,albums.* FROM items \n\
       \  INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \  INNER JOIN albums ON albums.id = items.primary_album\n\
       \  WHERE items.uuid IS ?"

  let images_of_share =
    (octets ->* full)
    @@ "SELECT items.*,accounts.*,albums.* FROM shares\n\
       \    INNER JOIN items_of_album ON items_of_album.album_id = \
        shares.album_id\n\
       \    INNER JOIN items ON items.id = items_of_album.item_id\n\
       \    INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \    INNER JOIN albums ON albums.id = items.primary_album\n\
       \    WHERE shares.uuid IS ?"

  let images_of_album =
    (int ->* full)
    @@ "SELECT items.*,accounts.*,albums.* FROM items\n\
       \    INNER JOIN items_of_album ON items_of_album.album_id = ?\n\
       \    INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \    INNER JOIN albums ON albums.id = items.primary_album\n\
       \    WHERE items.id IS items_of_album.item_id"

  let exists_with_name_in_primary_album =
    (t2 string int ->! bool)
    @@ {|
      SELECT EXISTS(
        SELECT 1
          FROM items
          WHERE items.name IS ?
            AND items.primary_album IS ?)|}

  let is_image_of_share =
    (t2 int octets ->! bool)
    @@ {|
        SELECT EXISTS(
          SELECT 1
            FROM items_of_album
          INNER JOIN albums ON albums.id = items_of_album.album_id
          INNER JOIN items  ON items.id = ?
          INNER JOIN shares ON shares.album_id = albums.id
            WHERE items_of_album.item_id IS items.id
              AND shares.uuid IS ?)|}
end

open Lwt_result.Syntax

let t = Query.caqti_type

let to_item ({ id; uuid; source; metadata; _ }, owner, primary_album) =
  let id = Option.get_exn_or "Item must have an id" id in
  { Types.Image.id; uuid; owner; primary_album; source; metadata }

let to_db_repr { Types.Image.id; uuid; owner; primary_album; source; metadata }
    =
  let primary_album_id =
    Option.map (fun { Types.Album.id; _ } -> id) primary_album
  in
  {
    id = Some id;
    uuid;
    owner_id = owner.id;
    primary_album_id;
    source;
    metadata;
  }

let insert (module Db : Caqti_lwt.CONNECTION) t =
  let* id = Db.find Query.insert t in
  let+ result = Db.find Query.select_by_id id in
  to_item result

let update (module Db : Caqti_lwt.CONNECTION) t =
  log.debug (fun l -> l "Going to update");
  Db.exec Query.update (to_db_repr t)

let images_of_share (module Db : Caqti_lwt.CONNECTION) ~key =
  let key = Uuidm.to_binary_string key in
  let+ results = Db.collect_list Query.images_of_share key in
  List.map ~f:to_item results

let images_of_album (module Db : Caqti_lwt.CONNECTION) ~album_id =
  let+ images = Db.collect_list Query.images_of_album album_id in
  List.map images ~f:to_item

let find_by_id (module DB : Caqti_lwt.CONNECTION) ~id =
  let+ result = DB.find Query.select_by_id id in
  to_item result

let find_by_path (module DB : Caqti_lwt.CONNECTION) ~path =
  let+ result = DB.find_opt Query.select_by_path path in
  Option.map to_item result

let find_by_key (module DB : Caqti_lwt.CONNECTION) ~uuid =
  let+ result = DB.find_opt Query.select_by_key (Uuidm.to_binary_string uuid) in
  Option.map to_item result

let is_image_of_share ~image_id (share : Share.t)
    (module Db : Caqti_lwt.CONNECTION) =
  let key = Uuidm.to_binary_string share.key in
  Db.find Query.is_image_of_share (image_id, key)

let image_exists_in_primary_album ~name ~album_id
    (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.exists_with_name_in_primary_album (name, album_id)
