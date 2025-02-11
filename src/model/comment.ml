let log = Config.sub_log "model"

type t = {
  id : int;
  item : Image.t;
  (* parent_comment : int option; todo*)
  post_time : float;
  author : User.id;
  text : string;
}

let to_message ?session_id { text; id; item; author; _ } =
  match author with
  | Anonymous { id = user_id; username } ->
      let editor =
        Option.map_or ~default:false (String.equal user_id) session_id
      in
      { Messages.Comment.id; item_key = item.key; text; username; editor }
  | _ -> failwith "not implemented"

module Schema = struct
  let table =
    {| CREATE TABLE comments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      item_key VARCHAR(255),
      post_time FLOAT,
      anonymous BOOLEAN,
      anon_id VARCHAR(255),
      anon_name VARCHAR(255),
      text BLOB,
      FOREIGN KEY(item_key) REFERENCES items(key)) |}

  let add_foreign_key_index =
    {| CREATE INDEX comments_item_key_index ON comments(item_key) |}

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 1 Migration.Builder.(empty >> add_foreign_key_index))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqty_author =
    let open User in
    let encode author =
      match author with
      | Anonymous { id; username } -> Ok (true, id, username)
      | Registered { id; username; _ } -> Ok (false, Int.to_string id, username)
    in
    let decode (anonymous, id, username) =
      let author =
        if anonymous then Anonymous { id; username } else assert false
      in
      Ok author
    in
    let rep = t3 bool string string in
    custom ~encode ~decode rep

  let caqti_type =
    (* todo: this is hacky since the type does not reflect the table content
       anymore *)
    let encode { id; item; post_time; author; text } =
      Ok (id, item.key, (post_time, author, text), item)
    in
    let decode (id, _item_key, (post_time, author, text), item) =
      Ok { id; item; post_time; author; text }
    in
    let rep =
      t4 int string (t3 float caqty_author string) Image.Query.caqti_type
    in
    custom ~encode ~decode rep

  let insert =
    (t3 string float (t2 caqty_author string) ->. unit)
    @@ "INSERT INTO comments (item_key, post_time, anonymous, anon_id, \
        anon_name, text) VALUES (?,?,?,?,?,?)"

  let select_by_item =
    Caqti_type.(string ->* caqti_type)
    @@ {|SELECT comments.*, items.* FROM comments
      INNER JOIN items ON items.key = comments.item_key
      WHERE item_key IS ? ORDER BY post_time DESC |}

  let count_by_item =
    Caqti_type.(string ->! int)
    @@ "SELECT COUNT(*) FROM comments WHERE item_key IS ?"

  let select_by_share =
    (Caqti_request.param_type Image.Query.images_of_share ->* caqti_type)
    @@ {|
      SELECT comments.*, items.* FROM comments
      INNER JOIN items ON items.key = comments.item_key
      WHERE item_key IN (
        SELECT items.key FROM shares
        INNER JOIN items_of_album ON items_of_album.album_id = shares.album_id
        INNER JOIN items ON items.key = items_of_album.item_key
        WHERE shares.key IS ?)
      ORDER BY post_time DESC |}

  let delete =
    Caqti_type.(t2 int string ->. unit)
    @@ "DELETE FROM comments WHERE id IS ? AND anon_id IS ?"
end

let insert ~item_key ~body author (module Db : Caqti_lwt.CONNECTION) =
  let post_time = Unix.gettimeofday () in
  Db.exec Query.insert (item_key, post_time, (author, body))

let for_item ~item_key (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.select_by_item item_key

let for_share ~share_key (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.select_by_share share_key

let count_for_item ~item_key (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.count_by_item item_key

let delete ~id ~session_id (module Db : Caqti_lwt.CONNECTION) =
  Db.exec Query.delete (id, session_id)
