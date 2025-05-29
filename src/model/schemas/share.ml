type t = {
  id : int option;
  key : string;
  enabled : bool;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album : Types.Album.t;
}

let print fmt t = Format.fprintf fmt "%s\t%s" t.key t.album.name

module Schema = struct
  let table =
    {|
    CREATE TABLE shares (
      key VARCHAR(255) NOT NULL PRIMARY KEY,
      enabled BOOLEAN DEFAULT true,
      anon_comments_enabled BOOLEAN DEFAULT true,
      anon_comments_locked BOOLEAN DEFAULT false,
      album_id INT) |}

  let table_v2 =
    {|
    CREATE TABLE shares_v2 (
      id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
      key VARCHAR(255) UNIQUE,
      enabled BOOLEAN DEFAULT true,
      anon_comments_enabled BOOLEAN DEFAULT true,
      anon_comments_locked BOOLEAN DEFAULT false,
      album_id INT) |}

  let table_v3 =
    {|
    CREATE TABLE shares_v3 (
      id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
      uuid BLOB UNIQUE,
      enabled BOOLEAN DEFAULT true,
      anon_comments_enabled BOOLEAN DEFAULT true,
      anon_comments_locked BOOLEAN DEFAULT false,
      album_id INT,
      FOREIGN KEY(album_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let to_v2 =
    let copy =
      Migration.Query {| INSERT INTO shares_v2 SELECT rowid, * FROM shares |}
    in
    Migration_utils.alter_table ~table_name:"shares"
      ~temp_table_name:"shares_v2" ~temp_table:table_v2 ~copy ()

  let to_v3 =
    let copy =
      Migration.Query {| INSERT INTO shares_v3 SELECT * FROM shares |}
    in
    Migration_utils.alter_table ~table_name:"shares"
      ~temp_table_name:"shares_v3" ~temp_table:table_v3 ~copy ()

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 1 Migration.Builder.(empty >>? to_v2)
      |> add 2 Migration.Builder.(empty >>? to_v3))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  (* todo: harder to provision with this: but we should use it
        FOREIGN KEY(album_id) REFERENCES albums(id))*)
  let caqti_type =
    let encode
        { id; key; enabled; anon_comments_enabled; anon_comments_locked; album }
        =
      Ok
        ( ( (id, key),
            enabled,
            anon_comments_enabled,
            (anon_comments_locked, album.id) ),
          album )
    in
    let decode
        ( ( (id, key),
            enabled,
            anon_comments_enabled,
            (anon_comments_locked, _album_id) ),
          album ) =
      Ok
        { id; key; enabled; anon_comments_enabled; anon_comments_locked; album }
    in
    let rep =
      t2 (t4 (t2 (option int) string) bool bool (t2 bool int)) Album.t
    in
    custom ~encode ~decode rep

  let insert =
    (t2 octets int ->. unit)
    @@ {|
      INSERT INTO shares (uuid, album_id)
      VALUES (?, ?)
    |}

  let list =
    (unit ->* caqti_type)
    @@ {|
    SELECT shares.*, albums.* FROM shares
    INNER JOIN albums ON albums.id = shares.album_id |}

  let find_share =
    (octets ->? caqti_type)
    @@ {|
    SELECT shares.*, albums.* FROM shares
    INNER JOIN albums ON albums.id = shares.album_id
    WHERE shares.uuid IS ?|}
end

let list (module Db : Caqti_lwt.CONNECTION) () = Db.collect_list Query.list ()

let insert (module Db : Caqti_lwt.CONNECTION) ~key ~album =
  Db.exec Query.insert (key, album.Types.Album.id)

let of_key (module Db : Caqti_lwt.CONNECTION) ~share_key =
  Db.find_opt Query.find_share share_key
