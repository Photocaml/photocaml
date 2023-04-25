type t = {
  key : string;
  enabled : bool;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album : Album.t;
}

module Schema = struct
  let table =
    {|
    CREATE TABLE shares (
      key VARCHAR(255) NOT NULL PRIMARY KEY,
      enabled BOOLEAN DEFAULT true,
      anon_comments_enabled BOOLEAN DEFAULT true,
      anon_comments_locked BOOLEAN DEFAULT false,
      album_id INT) |}

  let migrations = [| [| [ table ] |] |]
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  (* todo: harder to provision with this: but we should use it
        FOREIGN KEY(album_id) REFERENCES albums(id))*)
  let caqti_type =
    let encode
        { key; enabled; anon_comments_enabled; anon_comments_locked; album } =
      Ok
        ( (key, enabled, anon_comments_enabled, (anon_comments_locked, album.id)),
          album )
    in
    let decode
        ( ( key,
            enabled,
            anon_comments_enabled,
            (anon_comments_locked, _album_id) ),
          album ) =
      Ok { key; enabled; anon_comments_enabled; anon_comments_locked; album }
    in
    let rep =
      tup2 (tup4 string bool bool (tup2 bool int)) Album.Query.caqti_type
    in
    custom ~encode ~decode rep

  let insert =
    (tup2 string int ->. unit)
    @@ {|
      INSERT INTO shares (key, album_id)
      VALUES (?, ?)
    |}

  let find_share =
    (string ->? caqti_type)
    @@ {|
    SELECT shares.*, albums.* FROM shares
    INNER JOIN albums ON albums.id = shares.album_id
    WHERE shares.key IS ?|}
end

let insert (module Db : Caqti_lwt.CONNECTION) ~key ~album =
  Db.exec Query.insert (key, album.Album.id)

let of_key (module Db : Caqti_lwt.CONNECTION) ~share_key =
  Db.find_opt Query.find_share share_key
