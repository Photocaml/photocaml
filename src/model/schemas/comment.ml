module User = Types.User

let log = Config.sub_log "model"

module Schema = struct
  let table_v1 =
    {| CREATE TABLE comments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      parent_id INTEGER DEFAULT NULL,
      uuid BLOB UNIQUE NOT NULL,
      item_id INTEGER,
      album_id INTEGER,
      share_id INTEGER,
      deleted BOOLEAN NOT NULL DEFAULT false,
      post_time FLOAT,
      anonymous BOOLEAN,
      anon_id VARCHAR(255),
      anon_name VARCHAR(255),
      account_id INTEGER DEFAULT NULL,
      reaction VARCHER(255) DEFAULT NULL,
      text TEXT,

      FOREIGN KEY(item_id) REFERENCES items(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(album_id) REFERENCES albums(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(share_id) REFERENCES shares(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(parent_id) REFERENCES comments(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
      FOREIGN KEY(account_id) REFERENCES accounts(id)) |}

  let add_foreign_key_index =
    [
      {| CREATE INDEX comments_key_index ON comments(uuid) |};
      {| CREATE INDEX comments_item_id ON comments(item_id) |};
      {| CREATE INDEX comments_album_id ON comments(album_id) |};
      {| CREATE INDEX comments_account_id ON comments(account_id) |};
    ]

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table_v1 >>* add_foreign_key_index))
end

type t = {
  id : int option;
  parent_id : int option;
  uuid : Uuidm.t;
  item_id : int option;
  album_id : int;
  share_id : int option;
  deleted : bool;
  post_time : float;
  author : User.id;
  reaction : string option;
  text : string option;
}

let to_comment
    {
      id;
      parent_id;
      uuid;
      item_id = _;
      album_id;
      share_id;
      deleted;
      post_time;
      author;
      reaction;
      text;
    } item =
  let id = Option.get_exn_or "Comment must have an id" id in
  let content =
    match (reaction, text) with
    | None, None ->
        raise
          (Invalid_argument "Comment record must have a reaction or a text.")
    | Some reaction, None -> Types.Comment.Reaction reaction
    | reaction, Some text -> Text { reaction; text }
  in
  {
    Types.Comment.id;
    parent_id;
    uuid;
    item;
    album_id;
    share_id;
    deleted;
    post_time;
    author;
    content;
  }

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_author = t4 bool (option string) (option string) (option int)

  let caqti_type =
    (* todo: this is hacky since the type does not reflect the table content
       anymore *)
    let encode
        {
          id;
          parent_id;
          uuid;
          item_id;
          album_id;
          share_id;
          deleted;
          post_time;
          author;
          reaction;
          text;
        } =
      let author =
        match author with
        | Anonymous { id; username; shares = _ } ->
            (true, Some id, Some username, None)
        | Registered { id; _ } -> (false, None, None, Some id)
      in
      Ok
        ( id,
          parent_id,
          Uuidm.to_binary_string uuid,
          item_id,
          album_id,
          share_id,
          deleted,
          post_time,
          author,
          (reaction, text),
          None )
    in
    let decode
        ( id,
          parent_id,
          uuid,
          item_id,
          album_id,
          share_id,
          deleted,
          post_time,
          author,
          (reaction, text),
          account ) =
      let author =
        match (author, account) with
        | (true, Some id, Some username, None), None ->
            User.Anonymous { id; username; shares = String.Set.empty }
        | (false, None, None, Some _), Some account -> Registered account
        | _ -> raise (Invalid_argument "Must be anon or author")
      in
      let uuid =
        Uuidm.of_binary_string uuid
        |> Option.get_exn_or "Invalid UUID in database"
      in
      Ok
        {
          id;
          parent_id;
          uuid;
          item_id;
          album_id;
          share_id;
          deleted;
          post_time;
          author;
          reaction;
          text;
        }
    in
    let rep =
      t11 (option int) (option int) octets (option int) int (option int) bool
        float caqti_author
        (t2 (option string) (option string))
        (option Account.t)
    in
    custom ~encode ~decode rep

  let insert =
    t9 (option int) (option int) octets int (option int) float caqti_author
      (option string) (option string)
    ->! int
    @@ "INSERT INTO comments (parent_id, item_id, uuid, album_id, share_id, \
        post_time, anonymous, anon_id, anon_name, account_id, reaction, text) \
        VALUES (?,?,?,?,?,?,?,?,?,?,?,?) RETURNING id"

  let select_by_id =
    Caqti_type.(int ->! t3 caqti_type (option Item.t) (option Account.t))
    @@ {|SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      LEFT JOIN items ON items.id = comments.item_id
      LEFT JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.id IS ? |}

  let select_by_uuid =
    Caqti_type.(octets ->! t3 caqti_type (option Item.t) (option Account.t))
    @@ {|SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      LEFT JOIN items ON items.id = comments.item_id
      LEFT JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.uuid IS ? |}

  let select_by_item =
    Caqti_type.(int ->* t3 caqti_type (option Item.t) (option Account.t))
    @@ {|SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      LEFT JOIN items ON items.id = comments.item_id
      LEFT JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.item_id IS ? ORDER BY post_time DESC |}

  let count_by_item_and_album =
    Caqti_type.(t2 int int ->! int)
    @@ "SELECT COUNT(*) FROM comments WHERE item_id IS ? AND album_id is ?"

  let count_by_item_and_share =
    Caqti_type.(t2 int int ->! int)
    @@ "SELECT COUNT(*) FROM comments WHERE item_id IS ? AND share_id is ?"

  let select_by_share =
    (int ->* t3 caqti_type (option Item.t) (option Account.t))
    @@ {|
      SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      LEFT JOIN items ON items.id = comments.item_id
      LEFT JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.share_id IS ?
      ORDER BY post_time DESC |}

  let select_by_album =
    (int ->* t3 caqti_type (option Item.t) (option Account.t))
    @@ {|
      SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      LEFT JOIN items ON items.id = comments.item_id
      LEFT JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE comments.album_id IS ?
      ORDER BY post_time DESC |}

  let select_item_reactions =
    t5 int int (option int) (option string) (option int)
    ->? t3 caqti_type (option Item.t) (option Account.t)
    @@ {|
    SELECT comments.*, author.*, items.*, item_owner.* FROM comments
      LEFT JOIN items ON items.id = comments.item_id
      LEFT JOIN accounts AS item_owner ON item_owner.id = items.owner_id
      LEFT JOIN accounts AS author ON author.id = comments.account_id
      WHERE
          comments.reaction IS NOT NULL
      AND comments.text IS NULL
      AND comments.item_id IS ?
      AND comments.album_id IS ?
      AND comments.share_id IS ?
      AND comments.anon_id IS ?
      AND comments.account_id IS ?
      ORDER BY post_time DESC|}

  let delete =
    Caqti_type.(int ->. unit) @@ "DELETE FROM comments WHERE id IS ? "
end

open Result.Infix

let maybe_item item owner =
  match (item, owner) with
  | Some item, Some owner -> Some (Item.to_item (item, owner, None))
  | _, _ -> None

let insert (module Db : Caqti_miou.CONNECTION) ~item_id ~parent_id ~uuid
    ~album_id ~share_id ~post_time ~author ~reaction ~body =
  let uuid = Uuidm.to_binary_string uuid in
  let* id =
    Db.find Query.insert
      ( parent_id,
        item_id,
        uuid,
        album_id,
        share_id,
        post_time,
        author,
        reaction,
        body )
  in
  let+ comment, item, item_owner = Db.find Query.select_by_id id in
  to_comment comment (maybe_item item item_owner)

let by_id (module Db : Caqti_miou.CONNECTION) ~id =
  let+ comment, item, item_owner = Db.find Query.select_by_id id in
  to_comment comment (maybe_item item item_owner)

let by_uuid uuid (module Db : Caqti_miou.CONNECTION) =
  let uuid = Uuidm.to_binary_string uuid in
  let+ comment, item, item_owner = Db.find Query.select_by_uuid uuid in
  to_comment comment (maybe_item item item_owner)

let for_item ~item_id (module Db : Caqti_miou.CONNECTION) =
  let+ results = Db.collect_list Query.select_by_item item_id in
  List.map
    ~f:(fun (comment, item, item_owner) ->
      to_comment comment (maybe_item item item_owner))
    results

let for_share ~share_id (module Db : Caqti_miou.CONNECTION) =
  let+ results = Db.collect_list Query.select_by_share share_id in
  List.map
    ~f:(fun (comment, item, item_owner) ->
      to_comment comment (maybe_item item item_owner))
    results

let for_album ~album_id (module Db : Caqti_miou.CONNECTION) =
  let+ results =
    Db.collect_list Query.select_by_album album_id
    |> Utils.Error_handling.log_call_or_retrieve_error log
  in
  List.map
    ~f:(fun (comment, item, item_owner) ->
      to_comment comment (maybe_item item item_owner))
    results

let total_count_for_item ~item_id ~album_id (module Db : Caqti_miou.CONNECTION)
    =
  Db.find Query.count_by_item_and_album (item_id, album_id)

let count_for_item ~item_id ~share_id (module Db : Caqti_miou.CONNECTION) =
  Db.find Query.count_by_item_and_share (item_id, share_id)

let delete ~id (module Db : Caqti_miou.CONNECTION) = Db.exec Query.delete id

let user_reactions ~item_id ~album_id ~share_id ~anon_id ~user_id
    (module Db : Caqti_miou.CONNECTION) =
  let+ results =
    Db.find_opt Query.select_item_reactions
      (item_id, album_id, share_id, anon_id, user_id)
  in
  Option.map
    (fun (comment, item, item_owner) ->
      to_comment comment (maybe_item item item_owner))
    results
