open Types.Tag

module Schema = struct
  let tags_table =
    {| CREATE TABLE tags (
      id INTEGER PRIMARY KEY,
      name VARCHAR(255) UNIQUE NOT NULL) |}

  let tags_of_items =
    {| CREATE TABLE tags_of_items (
      item_id INTEGER NOT NULL,
      tag_id INTEGER NOT NULL,
      score FLOAT NOT NULL,
      box_xmin FLOAT NOT NULL,
      box_ymin FLOAT NOT NULL,
      box_xmax FLOAT NOT NULL,
      box_ymax FLOAT NOT NULL,
      UNIQUE
        (item_id,tag_id,score,box_xmin,box_ymin,box_xmax,box_ymax)
        ON CONFLICT IGNORE,
      FOREIGN KEY(item_id) REFERENCES items(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(tag_id) REFERENCES tags(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let add_foreign_key_indexes =
    [
      {| CREATE INDEX tags_of_items_item_id_index
        ON tags_of_items(item_id) |};
      {| CREATE INDEX items_of_album_tag_id_index
        ON tags_of_items(tag_id) |};
    ]

  let migrations =
    Int_map.(
      empty
      |> add 0
           Migration.Builder.(
             empty >> tags_table >> tags_of_items >>* add_foreign_key_indexes))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let t =
    let encode { id; name } = Ok (id, name) in
    let decode (id, name) = Ok { id; name } in
    let rep = t2 (option int) string in
    custom ~encode ~decode rep

  let position =
    let encode position =
      let x_min, x_max, y_min, y_max =
        match position with
        | None -> Option.(none, none, none, none)
        | Box { x_min; x_max; y_min; y_max } ->
            (Some x_min, Some x_max, Some y_min, Some y_max)
      in
      Ok (x_min, x_max, y_min, y_max)
    in
    let decode (x_min, x_max, y_min, y_max) =
      let position =
        match (x_min, x_max, y_min, y_max) with
        | Some x_min, Some x_max, Some y_min, Some y_max ->
            Box { x_min; x_max; y_min; y_max }
        | _ -> None
      in
      Ok position
    in
    let rep = t4 (option float) (option float) (option float) (option float) in
    custom ~encode ~decode rep
  (*
  let for_item =
    let encode { tag; score; position } = Ok (tag, score, position) in
    let decode (tag, score, position) = Ok { tag; score; position } in
    let rep = t3 t (option float) position in
    custom ~encode ~decode rep *)

  let find_by_name = (string ->? t) @@ "SELECT * FROM tags WHERE name IS ?"

  let find_or_insert =
    (string ->! t) @@ {| INSERT INTO tags (name) VALUES (?) RETURNING * |}

  let add_item_tag =
    (t4 int int (option float) position ->. unit)
    @@ "INSERT INTO tags_of_items VALUES (?, ?, ?, ?, ?, ?, ?) "
end

let find_tag (module Db : Caqti_miou.CONNECTION) ~name =
  Db.find_opt Query.find_by_name name

let find_or_create (module Db : Caqti_miou.CONNECTION) ~name =
  Db.find Query.find_or_insert name

let tag_item (module Db : Caqti_miou.CONNECTION) ~item_id tag =
  let tag_id = Option.get_exn_or "Tag should have an id" tag.tag.id in
  Db.exec Query.add_item_tag (item_id, tag_id, tag.score, tag.position)
