module Log = (val Config.sub_log "photocaml.model.image")

module Schema = struct
  let table_v1 =
    {| CREATE TABLE items (
      id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
      uuid BLOB UNIQUE NOT NULL,
      owner_id INTEGER NOT NULL,
      primary_album INTEGER DEFAULT NULL,
      kind VARCHAR(255) NOT NULL,
      date_taken FLOAT NOT NULL,
      date_taken_offset INT NOT NULL DEFAULT 0,
      title VARCHAR(255) NOT NULL,
      description TEXT DEFAULT NULL,
      filename VARCHAR(255) NOT NULL,
      path_in_library VARCHAR(255) UNIQUE,
      st_size INT NOT NULL,
      st_mtime FLOAT NOT NULL,
      st_ctime FLOAT NOT NULL,
      initial_file_hash VARCHAR(255) NOT NULL,
      initial_file_size INT NOT NULL,
      deleted_on FLOAT DEFAULT NULL,
      marked_for_device_deletion_on FLOAT DEFAULT NULL,
      metadata BLOB NOT NULL,

      FOREIGN KEY(owner_id) REFERENCES accounts(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(primary_album) REFERENCES albums(id)) |}

  let type_v1 =
    Caqti_type.Std.(
      t11 (option int) octets int (option int) string float int string
        (option string)
        (t9 string (option fpath) int float float string int (option float)
           (option float))
        octets)

  let indexes =
    [
      {| CREATE INDEX items_key_index ON items(uuid) |};
      {| CREATE INDEX items_owner_index ON items(owner_id) |};
      {| CREATE INDEX items_primary_album_index ON items(primary_album) |};
      {| CREATE INDEX items_path_in_library_index ON items(path_in_library) |};
      {| CREATE INDEX items_mtime_index ON items(st_mtime) |};
      {| CREATE INDEX items_initial_file_hash_index ON items(initial_file_hash) |};
    ]

  let migrations =
    Int_map.(empty |> add 0 Migration.Builder.(empty >> table_v1 >>* indexes))
end

type t = {
  id : int option;
  uuid : Uuidm.t;
  owner_id : int;
  primary_album_id : int option;
  kind : Types.Item.kind;
  date_taken : float;
  date_taken_offset : int;
  title : string;
  description : string option;
  source : Types.Item.source;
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
          kind;
          date_taken;
          date_taken_offset;
          title;
          description;
          source =
            {
              filename;
              path_in_library;
              st_size;
              st_mtime;
              st_ctime;
              initial_file_hash;
              initial_file_size;
              deleted_on;
              marked_for_device_deletion_on;
            };
          metadata;
        } =
      let kind = Types.Item.kind_to_tag kind in
      let metadata = Marshal.to_string metadata [] in
      Ok
        ( id,
          Uuidm.to_binary_string uuid,
          owner_id,
          primary_album_id,
          kind,
          date_taken,
          date_taken_offset,
          title,
          description,
          ( filename,
            path_in_library,
            st_size,
            st_mtime,
            st_ctime,
            initial_file_hash,
            initial_file_size,
            deleted_on,
            marked_for_device_deletion_on ),
          metadata )
    in
    let decode
        ( id,
          uuid,
          owner_id,
          primary_album_id,
          kind,
          date_taken,
          date_taken_offset,
          title,
          description,
          ( filename,
            path_in_library,
            st_size,
            st_mtime,
            st_ctime,
            initial_file_hash,
            initial_file_size,
            deleted_on,
            marked_for_device_deletion_on ),
          metadata ) =
      let kind = Types.Item.kind_of_tag kind in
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
          kind;
          date_taken;
          date_taken_offset;
          title;
          description;
          source =
            {
              filename;
              path_in_library;
              st_size;
              st_mtime;
              st_ctime;
              initial_file_hash;
              initial_file_size;
              deleted_on;
              marked_for_device_deletion_on;
            };
          metadata;
        }
    in
    custom ~encode ~decode Schema.type_v1

  let full = t3 caqti_type Account.t (option Album.t)

  let insert =
    (caqti_type ->! int)
    @@ "INSERT INTO items VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?) \
        RETURNING items.id"

  let update =
    (caqti_type ->. unit)
    @@ "UPDATE items SET \
        (uuid,owner_id,primary_album,kind,date_taken,date_taken_offset,title,description,filename,path_in_library,st_size,st_mtime,st_ctime,initial_file_hash,initial_file_size,deleted_on,marked_for_device_deletion_on,metadata) \
        = ($2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19) \
        WHERE items.id = $1"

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

  let select_by_owner ~excluded_album ?(limit = 50) ~offset () =
    let open Caqti_query in
    let base_query =
      of_string_exn
        "SELECT items.*,accounts.*,albums.* FROM items \n\
        \  INNER JOIN accounts ON accounts.id = items.owner_id\n\
        \  INNER JOIN albums ON albums.id = items.primary_album\n\
        \  WHERE items.owner_id IS ?"
    in
    let int i = V (Caqti_type.Field.Int, i) in
    let order_by = L " ORDER BY items.date_taken DESC" in
    let limit = S [ L " LIMIT "; int limit; L " OFFSET "; int offset ] in
    Caqti_request.create Caqti_type.int full Caqti_mult.zero_or_more @@ fun _ ->
    match excluded_album with
    | None -> S [ base_query; order_by; limit ]
    | Some id ->
        S
          [
            base_query;
            L
              " AND NOT EXISTS (SELECT 1 FROM items_of_album\n\
              \                 WHERE items_of_album.item_id = items.id\n\
              \                 AND items_of_album.album_id = ";
            V (Caqti_type.Field.Int, id);
            L ")";
            order_by;
            limit;
          ]

  let images_of_share =
    (octets ->* full)
    @@ "SELECT items.*,accounts.*,albums.* FROM shares\n\
       \    INNER JOIN items_of_album ON items_of_album.album_id = \
        shares.album_id\n\
       \    INNER JOIN items ON items.id = items_of_album.item_id\n\
       \    INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \    INNER JOIN albums ON albums.id = items.primary_album\n\
       \    WHERE shares.uuid IS ?\n\
       \    ORDER BY items.date_taken DESC"

  let images_of_album =
    (int ->* full)
    @@ "SELECT items.*,accounts.*,albums.* FROM items\n\
       \    INNER JOIN items_of_album ON items_of_album.album_id = ?\n\
       \    INNER JOIN accounts ON accounts.id = items.owner_id\n\
       \    INNER JOIN albums ON albums.id = items.primary_album\n\
       \    WHERE items.id IS items_of_album.item_id\n\
       \    ORDER BY items.date_taken DESC"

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

open Result.Infix

let t = Query.caqti_type

let to_item
    ( {
        id;
        uuid;
        title;
        description;
        kind;
        date_taken;
        date_taken_offset;
        source;
        metadata;
        _;
      },
      owner,
      primary_album ) =
  let id = Option.get_exn_or "Item must have an id" id in
  {
    Types.Item.id;
    uuid;
    owner;
    primary_album;
    title;
    description;
    kind;
    date_taken;
    date_taken_offset;
    source;
    metadata;
  }

let to_db_repr
    {
      Types.Item.id;
      uuid;
      owner;
      primary_album;
      title;
      description;
      kind;
      date_taken;
      date_taken_offset;
      source;
      metadata;
    } =
  let primary_album_id =
    Option.map (fun { Types.Album.id; _ } -> id) primary_album
  in
  {
    id = Some id;
    uuid;
    owner_id = owner.id;
    primary_album_id;
    title;
    description;
    kind;
    date_taken;
    date_taken_offset;
    source;
    metadata;
  }

let insert (module Db : Caqti_miou.CONNECTION) t =
  let* id = Db.find Query.insert t in
  let+ result = Db.find Query.select_by_id id in
  to_item result

let update (module Db : Caqti_miou.CONNECTION) t =
  Log.debug (fun l -> l "Going to update");
  Db.exec Query.update (to_db_repr t)

let images_of_share (module Db : Caqti_miou.CONNECTION) ~key =
  let key = Uuidm.to_binary_string key in
  let+ results = Db.collect_list Query.images_of_share key in
  List.map ~f:to_item results

let images_of_album (module Db : Caqti_miou.CONNECTION) ~album_id =
  let+ images = Db.collect_list Query.images_of_album album_id in
  List.map images ~f:to_item

let find_by_id (module DB : Caqti_miou.CONNECTION) ~id =
  let+ result = DB.find Query.select_by_id id in
  to_item result

let find_by_path (module DB : Caqti_miou.CONNECTION) ~path =
  let+ result = DB.find_opt Query.select_by_path path in
  Option.map to_item result

let find_by_key (module DB : Caqti_miou.CONNECTION) ~uuid =
  let+ result = DB.find_opt Query.select_by_key (Uuidm.to_binary_string uuid) in
  Option.map to_item result

let find_by_key' (module DB : Caqti_miou.CONNECTION) ~uuid =
  let+ result = DB.find Query.select_by_key (Uuidm.to_binary_string uuid) in
  to_item result

let find_by_owner ~owner_id ?excluded_album ?limit ~offset
    (module DB : Caqti_miou.CONNECTION) =
  let+ images =
    DB.collect_list
      Query.(select_by_owner ~excluded_album ?limit ~offset ())
      owner_id
  in
  List.map images ~f:to_item

let is_image_of_share ~image_id (share : Share.t)
    (module Db : Caqti_miou.CONNECTION) =
  let key = Uuidm.to_binary_string share.key in
  Db.find Query.is_image_of_share (image_id, key)

let image_exists_in_primary_album ~name ~album_id
    (module Db : Caqti_miou.CONNECTION) =
  Db.find Query.exists_with_name_in_primary_album (name, album_id)
