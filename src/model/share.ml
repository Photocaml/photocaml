type t = {
  key : string;
  enabled : bool;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album_id : int;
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
        { key; enabled; anon_comments_enabled; anon_comments_locked; album_id }
        =
      Ok (key, enabled, anon_comments_enabled, (anon_comments_locked, album_id))
    in
    let decode
        (key, enabled, anon_comments_enabled, (anon_comments_locked, album_id))
        =
      Ok { key; enabled; anon_comments_enabled; anon_comments_locked; album_id }
    in
    let rep = tup4 string bool bool (tup2 bool int) in
    custom ~encode ~decode rep

  let find_share =
    (string ->? caqti_type) @@ "SELECT * FROM shares WHERE key IS ?"

  let find_share_images =
    (string ->* Image.Query.caqti_type)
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

let of_key (module Db : Caqti_lwt.CONNECTION) ~share_key =
  Db.find_opt Query.find_share share_key

let images (module Db : Caqti_lwt.CONNECTION) ~key =
  Db.collect_list Query.find_share_images key

let is_image_of_share ~image_key t (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.is_image_of_share (image_key, t.key)

(* let authorized ~share_key ~item_key db =
   let open Lwt_result.Syntax in
   let* share = of_key ~share_key db in
   match share with
   | Some share -> is_image_of_share ~image_key:item_key share db
   | None -> Lwt_result.return false *)

let session_field = "share_key"
