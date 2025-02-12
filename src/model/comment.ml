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

  let table_v2 =
    {| CREATE TABLE comments_v2 (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      item_key VARCHAR(255),
      post_time FLOAT,
      anonymous BOOLEAN,
      anon_id VARCHAR(255),
      anon_name VARCHAR(255),
      account_id INTEGER DEFAULT NULL,
      text BLOB,
      FOREIGN KEY(item_key) REFERENCES items(key)
      FOREIGN KEY(account_id) REFERENCES accounts(id)) |}

  let add_foreign_key_index =
    {| CREATE INDEX comments_item_key_index ON comments(item_key) |}

  let to_v2 =
    let copy =
      {| INSERT INTO comments_v2
           (id, item_key, post_time, anonymous, anon_id, anon_name, text)
           SELECT * FROM comments |}
    in
    Migration_utils.alter_table ~table_name:"comments"
      ~temp_table_name:"comments_v2" ~temp_table:table_v2 ~copy ()

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 1 Migration.Builder.(empty >> add_foreign_key_index)
      |> add 2 Migration.Builder.(empty >>* to_v2))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_author = t4 bool (option string) (option string) (option int)

  let caqti_type =
    (* todo: this is hacky since the type does not reflect the table content
       anymore *)
    let encode { id; item; post_time; author; text } =
      let author =
        match author with
        | Anonymous { id; username } -> (true, Some id, Some username, None)
        | Registered { id; _ } -> (false, None, None, Some id)
      in
      Ok (id, item.key, post_time, author, text, item, None)
    in
    let decode (id, _item_key, post_time, author, text, item, account) =
      let author =
        match (author, account) with
        | (true, Some id, Some username, None), None ->
            User.Anonymous { id; username }
        | (false, None, None, Some _), Some account -> Registered account
        | _ -> raise (Invalid_argument "Must be anon or author")
      in
      Ok { id; item; post_time; author; text }
    in
    let rep =
      t7 int string float caqti_author string Image.Query.caqti_type
        (option Account.Query.without_password)
    in
    custom ~encode ~decode rep

  let insert =
    (t4 string float caqti_author string ->. unit)
    @@ "INSERT INTO comments (item_key, post_time, anonymous, anon_id, \
        anon_name, account_id, text) VALUES (?,?,?,?,?,?,?)"

  let select_by_item =
    Caqti_type.(string ->* caqti_type)
    @@ {|SELECT comments.*, items.*, accounts.* FROM comments
      INNER JOIN items ON items.key = comments.item_key
      INNER JOIN accounts ON accounts.id = comments.account_id
      WHERE item_key IS ? ORDER BY post_time DESC |}

  let count_by_item =
    Caqti_type.(string ->! int)
    @@ "SELECT COUNT(*) FROM comments WHERE item_key IS ?"

  let select_by_share =
    (Caqti_request.param_type Image.Query.images_of_share ->* caqti_type)
    @@ {|
      SELECT comments.*, items.*, accounts.* FROM comments
      INNER JOIN items ON items.key = comments.item_key
      LEFT JOIN accounts ON accounts.id = comments.account_id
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
  let author =
    match author with
    | User.Anonymous { id; username } -> (true, Some id, Some username, None)
    | Registered { id; _ } -> (false, None, None, Some id)
  in
  Db.exec Query.insert (item_key, post_time, author, body)

let for_item ~item_key (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.select_by_item item_key

let for_share ~share_key (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.select_by_share share_key

let count_for_item ~item_key (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.count_by_item item_key

let delete ~id ~session_id (module Db : Caqti_lwt.CONNECTION) =
  Db.exec Query.delete (id, session_id)
