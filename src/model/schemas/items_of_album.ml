module Log = (val Config.sub_log "photocaml.model.images_of_albums")

type t = { album_id : int; item_id : int }

module Schema = struct
  let table_v1 =
    {| CREATE TABLE items_of_album (
      album_id INTEGER NOT NULL,
      item_id INTEGER NOT NULL,
      created_on FLOAT NOT NULL DEFAULT (unixepoch('subsec')),

      UNIQUE(album_id, item_id) ON CONFLICT IGNORE,

      FOREIGN KEY(album_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(item_id) REFERENCES items(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let add_foreign_key_indexes =
    [
      {| CREATE INDEX items_of_album_album_id_index
               ON items_of_album(album_id) |};
      {| CREATE INDEX items_of_album_item_id_index
               ON items_of_album(item_id) |};
    ]

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table_v1 >>* add_foreign_key_indexes))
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
    (caqti_type ->! int) ~oneshot:true
    @@ "INSERT INTO items_of_album (album_id,item_id) VALUES (?,?) RETURNING \
        ROWID"
end

let insert (module Db : Caqti_miou.CONNECTION) t = Db.find Query.insert t
