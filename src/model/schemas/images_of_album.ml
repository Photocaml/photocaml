let log = Config.sub_log "photocaml.model.images_of_albums"

type t = { album_id : int; item_id : int }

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

  let table_v3 =
    {| CREATE TABLE images_of_album_v3 (
      album_id INTEGER,
      item_id INTEGER,
      FOREIGN KEY(album_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(item_id) REFERENCES items(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let to_v2 =
    let copy =
      Migration.Query
        {| INSERT INTO images_of_album_v2 SELECT * FROM images_of_album |}
    in
    Migration_utils.alter_table ~table_name:"images_of_album"
      ~new_name:"items_of_album" ~temp_table_name:"images_of_album_v2"
      ~temp_table:table_v2 ~copy ()

  let to_v3 =
    let copy =
      Migration.Query
        {| INSERT INTO images_of_album_v3
             SELECT items_of_album.album_id, items.id FROM items_of_album
               INNER JOIN items ON hex(items_of_album.item_key) = hex(items.uuid)  |}
    in
    let add_foreign_key_indexes =
      [
        Migration.Query
          {| CREATE INDEX items_of_album_album_id_index
               ON items_of_album(album_id) |};
        Migration.Query
          {| CREATE INDEX items_of_album_item_id_index
               ON items_of_album(item_id) |};
      ]
    in
    Migration_utils.alter_table ~table_name:"items_of_album"
      ~temp_table_name:"images_of_album_v3" ~temp_table:table_v3 ~copy ()
    @ add_foreign_key_indexes

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 1 Migration.Builder.(empty >>? to_v2)
      |> add 2 Migration.Builder.(empty >|? to_v3))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode { album_id; item_id } = Ok (album_id, item_id) in
    let decode (album_id, item_id) = Ok { album_id; item_id } in
    let rep = t2 int int in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->. unit) @@ "INSERT INTO items_of_album VALUES (?,?)"

  let images_of_album =
    (int ->* string)
    @@ "SELECT items.uuid FROM items_of_album WHERE album_id IS ? INNER JOIN \
        items ON items.id = items_of_album.item_id"
end

let insert (module Db : Caqti_lwt.CONNECTION) t = Db.exec Query.insert t

let for_album (module Db : Caqti_lwt.CONNECTION) album =
  Db.collect_list Query.images_of_album album.album_id
