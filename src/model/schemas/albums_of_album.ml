module Log = (val Config.sub_log "photocaml.model.albums_of_albums")

type t = { parent_id : int; child_id : int }

module Schema = struct
  let table_v1 =
    {| CREATE TABLE albums_of_albums (
      parent_id INTEGER NOT NULL,
      child_id INTEGER NOT NULL,

      UNIQUE(parent_id, child_id) ON CONFLICT IGNORE,

      FOREIGN KEY(parent_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(child_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let add_foreign_key_indexes =
    [
      {| CREATE INDEX albums_of_albums_album_id_index
               ON albums_of_albums(parent_id) |};
      {| CREATE INDEX albums_of_albums_item_id_index
               ON albums_of_albums(child_id) |};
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
    let encode { parent_id; child_id } = Ok (parent_id, child_id) in
    let decode (parent_id, child_id) = Ok { parent_id; child_id } in
    let rep = t2 int int in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->! int) ~oneshot:true
    @@ "INSERT INTO albums_of_albums (parent_id,child_id) VALUES (?,?) \
        RETURNING ROWID"
end

let insert (module Db : Caqti_miou.CONNECTION) t = Db.find Query.insert t
