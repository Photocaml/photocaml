type t = {
  key : string;
  enabled : bool;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album : Album.t;
}

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let table =
    {|
    CREATE TABLE shares (
      key VARCHAR(255) NOT NULL PRIMARY KEY,
      enabled BOOLEAN DEFAULT true,
      anon_comments_enabled BOOLEAN DEFAULT true,
      anon_comments_locked BOOLEAN DEFAULT false,
      album_id INT) |}

  (* todo: harder to provision with this: but we should use it
        FOREIGN KEY(album_id) REFERENCES albums(id))*)
  let caqti_type =
    let encode
        { key; enabled; anon_comments_enabled; anon_comments_locked; album } =
      Ok (key, enabled, anon_comments_enabled, (anon_comments_locked, album))
    in
    let decode
        (key, enabled, anon_comments_enabled, (anon_comments_locked, album)) =
      Ok { key; enabled; anon_comments_enabled; anon_comments_locked; album }
    in
    let rep = tup4 string bool bool (tup2 bool Album.Query.caqti_type) in
    custom ~encode ~decode rep

  let insert =
    (tup2 string int ->. unit)
    @@ {|
      INSERT INTO shares (key, album_id)
      VALUES (?, ?)
    |}

  let find_share =
    (string ->? caqti_type)
    @@ "SELECT * FROM shares\n\
       \    INNER JOIN albums ON albums.id = shares.album_id\n\
       \    WHERE shares.key IS ?"

  let select_all =
    (unit ->* caqti_type)
    @@ "SELECT * FROM shares\n\
       \  INNER JOIN albums ON albums.id = shares.album_id"
end

let insert (module Db : Caqti_lwt.CONNECTION) ~key ~album =
  Db.exec Query.insert (key, album.Album.id)

let of_key (module Db : Caqti_lwt.CONNECTION) ~share_key =
  Db.find_opt Query.find_share share_key

let get_all (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.select_all ()
