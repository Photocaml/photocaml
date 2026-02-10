type t = {
  id : int option;
  key : Uuidm.t;
  created_on : float;
  enabled : bool;
  name : string option;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album : Types.Album.t;
}

let print fmt t =
  let key = Uuidm.to_string t.key in
  Format.fprintf fmt "%s\t%s" key t.album.name

module Schema = struct
  let table_v1 =
    {|
    CREATE TABLE shares (
      id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
      uuid BLOB NOT NULL UNIQUE,
      created_on FLOAT NOT NULL DEFAULT (unixepoch('subsec')),
      enabled BOOLEAN NOT NULL DEFAULT true,
      name VARCHAR(255) DEFAULT NULL,
      anon_comments_enabled BOOLEAN NOT NULL DEFAULT true,
      anon_comments_locked BOOLEAN NOT NULL DEFAULT false,
      album_id INT NOT NULL,
      FOREIGN KEY(album_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let migrations =
    Int_map.(empty |> add 0 Migration.Builder.(empty >> table_v1))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  (* todo: harder to provision with this: but we should use it
        FOREIGN KEY(album_id) REFERENCES albums(id))*)
  let caqti_type =
    let encode
        {
          id;
          key;
          created_on;
          enabled;
          name;
          anon_comments_enabled;
          anon_comments_locked;
          album;
        } =
      Ok
        ( ( (id, Uuidm.to_binary_string key),
            created_on,
            enabled,
            name,
            anon_comments_enabled,
            (anon_comments_locked, album.id) ),
          album )
    in
    let decode
        ( ( (id, key),
            created_on,
            enabled,
            name,
            anon_comments_enabled,
            (anon_comments_locked, _album_id) ),
          album ) =
      let key =
        Uuidm.of_binary_string key
        |> Option.get_exn_or "Invalid UUID in database"
      in
      Ok
        {
          id;
          key;
          created_on;
          enabled;
          name;
          anon_comments_enabled;
          anon_comments_locked;
          album;
        }
    in
    let rep =
      t2
        (t6
           (t2 (option int) octets)
           float bool (option string) bool (t2 bool int))
        Album.t
    in
    custom ~encode ~decode rep

  let insert =
    (t3 octets (option string) int ->. unit)
    @@ {|
      INSERT INTO shares (uuid, name, album_id)
      VALUES (?, ?, ?)
    |}

  let list =
    (unit ->* caqti_type)
    @@ {|
    SELECT shares.*, albums.* FROM shares
    INNER JOIN albums ON albums.id = shares.album_id |}

  let find_share =
    (octets ->! caqti_type)
    @@ {|
    SELECT shares.*, albums.* FROM shares
    INNER JOIN albums ON albums.id = shares.album_id
    WHERE shares.uuid IS ?|}

  let find_album_shares =
    (int ->* caqti_type)
    @@ {|
    SELECT shares.*,albums.* FROM shares
    INNER JOIN albums ON albums.id = shares.album_id
    WHERE album_id IS ?|}
end

let list (module Db : Caqti_miou.CONNECTION) () = Db.collect_list Query.list ()

let insert (module Db : Caqti_miou.CONNECTION) ~key ~name ~album =
  let key = Uuidm.to_binary_string key in
  Db.exec Query.insert (key, name, album.Types.Album.id)

let of_key (module Db : Caqti_miou.CONNECTION) ~share_key =
  let key = Uuidm.to_binary_string share_key in
  Db.find_opt Query.find_share key

let of_key' (module Db : Caqti_miou.CONNECTION) ~share_key =
  let key = Uuidm.to_binary_string share_key in
  Db.find Query.find_share key

let with_album (album : Types.Album.t) (module Db : Caqti_miou.CONNECTION) =
  Db.collect_list Query.find_album_shares album.id
