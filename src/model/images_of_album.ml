let log = Dream.sub_log "photocaml.model.images_of_albums"

type t = { album_id : int; image_key : string }

module Schema = struct
  let table =
    {| CREATE TABLE images_of_album (
      album_id INTEGER,
      image_key VARCHAR(255),
      FOREIGN KEY(album_id) REFERENCES albums(id)
      FOREIGN KEY(image_key) REFERENCES items(key)) |}

  let migrations = [| [| [ table ] |] |]
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode { album_id; image_key } = Ok (album_id, image_key) in
    let decode (album_id, image_key) = Ok { album_id; image_key } in
    let rep = tup2 int string in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->. unit) @@ "INSERT INTO images_of_album VALUES (?,?)"

  let images_of_album =
    (int ->* string)
    @@ "SELECT image_key FROM images_of_album WHERE album_id IS ?"
end

let for_album album (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.images_of_album album.album_id
