module User = Types.User

let log = Config.sub_log "model"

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
      item_id INTEGER,
      post_time FLOAT,
      anonymous BOOLEAN,
      anon_id VARCHAR(255),
      anon_name VARCHAR(255),
      account_id INTEGER DEFAULT NULL,
      text BLOB,
      FOREIGN KEY(item_id) REFERENCES items(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(account_id) REFERENCES accounts(id)) |}

  let add_foreign_key_index =
    {| CREATE INDEX comments_item_id ON comments(item_id) |}

  let to_v2 =
    let copy =
      Migration.Query
        {| INSERT INTO comments_v2
           SELECT comments.id, items.id, post_time, anonymous, NULL, anon_id, anon_name, text
           FROM comments INNER JOIN items ON hex(comments.item_key) = hex(items.key) |}
    in
    Migration_utils.alter_table ~table_name:"comments"
      ~temp_table_name:"comments_v2" ~temp_table:table_v2 ~copy ()
    @ [ Migration.Query add_foreign_key_index ]

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 2 Migration.Builder.(empty >>? to_v2))
end

type t = {
  id : int option;
  item_id : int;
  (* parent_comment : int option; todo*)
  post_time : float;
  author : User.id;
  text : string;
}

let to_comment { id; item_id = _; post_time; author; text } item =
  let id = Option.get_exn_or "Comment must have an id" id in
  { Types.Comment.id; item; post_time; author; text }

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_author = t4 bool (option string) (option string) (option int)

  let caqti_type =
    (* todo: this is hacky since the type does not reflect the table content
       anymore *)
    let encode { id; item_id; post_time; author; text } =
      let author =
        match author with
        | Anonymous { id; username; shares = _ } ->
            (true, Some id, Some username, None)
        | Registered { id; _ } -> (false, None, None, Some id)
      in
      Ok (id, item_id, post_time, author, text, None)
    in
    let decode (id, item_id, post_time, author, text, account) =
      let author =
        match (author, account) with
        | (true, Some id, Some username, None), None ->
            User.Anonymous { id; username; shares = String.Set.empty }
        | (false, None, None, Some _), Some account -> Registered account
        | _ -> raise (Invalid_argument "Must be anon or author")
      in
      Ok { id; item_id; post_time; author; text }
    in
    let rep =
      t6 (option int) int float caqti_author string (option Account.t)
    in
    custom ~encode ~decode rep

  let insert =
    (t4 int float caqti_author string ->! int)
    @@ "INSERT INTO comments (item_id, post_time, anonymous, anon_id, \
        anon_name, account_id, text) VALUES (?,?,?,?,?,?,?) RETURNING id"

  let select_by_id =
    Caqti_type.(int ->! t3 caqti_type Image.t Account.t)
    @@ {|SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      INNER JOIN items ON items.id = comments.item_id
      INNER JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.id IS ? |}

  let select_by_item =
    Caqti_type.(int ->* t3 caqti_type Image.t Account.t)
    @@ {|SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      INNER JOIN items ON items.id = comments.item_id
      INNER JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.item_id IS ? ORDER BY post_time DESC |}

  let count_by_item =
    Caqti_type.(int ->! int)
    @@ "SELECT COUNT(*) FROM comments WHERE item_id IS ?"

  let select_by_share =
    (octets ->* t3 caqti_type Image.t Account.t)
    @@ {|
      SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      INNER JOIN items ON items.id = comments.item_id
      INNER JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE item_id IN (
        SELECT items.id FROM shares
        INNER JOIN items_of_album ON items_of_album.album_id = shares.album_id
        INNER JOIN items ON items.id = items_of_album.item_id
        WHERE shares.uuid IS ?)
      ORDER BY post_time DESC |}

  let select_by_album =
    (int ->* t3 caqti_type Image.t Account.t)
    @@ {|
      SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      INNER JOIN items ON items.id = comments.item_id
      INNER JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE item_id IN (SELECT item_id FROM items_of_album WHERE album_id IS ?)
      ORDER BY post_time DESC |}

  let delete =
    Caqti_type.(int ->. unit) @@ "DELETE FROM comments WHERE id IS ? "
end

open Lwt_result.Syntax

let insert (module Db : Caqti_lwt.CONNECTION) ~item_id ~post_time ~author ~body
    =
  let* id = Db.find Query.insert (item_id, post_time, author, body) in
  let+ comment, item, item_owner = Db.find Query.select_by_id id in
  to_comment comment (Image.to_item (item, item_owner, None))

let by_id (module Db : Caqti_lwt.CONNECTION) ~id =
  let+ comment, item, item_owner = Db.find Query.select_by_id id in
  to_comment comment (Image.to_item (item, item_owner, None))

let for_item ~item_id (module Db : Caqti_lwt.CONNECTION) =
  let+ results = Db.collect_list Query.select_by_item item_id in
  List.map
    ~f:(fun (comment, item, item_owner) ->
      to_comment comment (Image.to_item (item, item_owner, None)))
    results

let for_share ~share_key (module Db : Caqti_lwt.CONNECTION) =
  let share_key = Uuidm.to_binary_string share_key in
  let+ results = Db.collect_list Query.select_by_share share_key in
  List.map
    ~f:(fun (comment, item, item_owner) ->
      to_comment comment (Image.to_item (item, item_owner, None)))
    results

let for_album ~album_id (module Db : Caqti_lwt.CONNECTION) =
  let+ results =
    Db.collect_list Query.select_by_album album_id
    |> Utils.Error_handling.log_call_or_retrieve_error log
  in
  List.map
    ~f:(fun (comment, item, item_owner) ->
      to_comment comment (Image.to_item (item, item_owner, None)))
    results

let count_for_item ~item_id (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.count_by_item item_id

let delete ~id (module Db : Caqti_lwt.CONNECTION) = Db.exec Query.delete id
