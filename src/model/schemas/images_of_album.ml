let log = Config.sub_log "photocaml.model.images_of_albums"

type t = { album_id : int; image_key : string }

module Schema = struct
  let table =
    {| CREATE TABLE images_of_album (
      album_id INTEGER,
      image_key VARCHAR(255),
      FOREIGN KEY(album_id) REFERENCES albums(id)
      FOREIGN KEY(image_key) REFERENCES items(key)) |}

  let table_v2 =
    {| CREATE TABLE images_of_album_v2 (
      album_id INTEGER,
      item_key VARCHAR(255),
      FOREIGN KEY(album_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(item_key) REFERENCES items(key)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let copy =
    Migration.Query
      {| INSERT INTO images_of_album_v2 SELECT * FROM images_of_album |}

  let to_v2 =
    Migration_utils.alter_table ~table_name:"images_of_album"
      ~new_name:"items_of_album" ~temp_table_name:"images_of_album_v2"
      ~temp_table:table_v2 ~copy ()

  let add_foreign_key_indexes =
    [
      {| CREATE INDEX items_of_album_album_id_index
        ON items_of_album(album_id) |};
      {| CREATE INDEX items_of_album_item_key_index
        ON items_of_album(item_key) |};
    ]

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 1 Migration.Builder.(empty >>?* to_v2 >>* add_foreign_key_indexes))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode { album_id; image_key } = Ok (album_id, image_key) in
    let decode (album_id, image_key) = Ok { album_id; image_key } in
    let rep = t2 int string in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->. unit) @@ "INSERT INTO items_of_album VALUES (?,?)"

  let images_of_album =
    (int ->* string)
    @@ "SELECT item_key FROM items_of_album WHERE album_id IS ?"
end

let insert (module Db : Caqti_lwt.CONNECTION) t = Db.exec Query.insert t

let for_album (module Db : Caqti_lwt.CONNECTION) album =
  Db.collect_list Query.images_of_album album.album_id
