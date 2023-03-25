let log = Dream.sub_log "model"

type t = {
  id : int;
  item_key : string;
  (* parent_comment : int option; todo*)
  post_time : float;
  author : User.id;
  text : string;
}

let to_message ?session_id
    { text; id; author = Anonymous { id = user_id; username } } =
  let editor = Option.map_or ~default:false (String.equal user_id) session_id in
  { Messages.Comment.id; text; username; editor }

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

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

  let caqty_author =
    let open User in
    let encode author =
      match author with Anonymous { id; username } -> Ok (true, id, username)
    in
    let decode (anonymous, id, username) =
      let author =
        if anonymous then Anonymous { id; username } else assert false
      in
      Ok author
    in
    let rep = tup3 bool string string in
    custom ~encode ~decode rep

  let caqti_type =
    let encode { id; item_key; post_time; author; text } =
      Ok (id, item_key, (post_time, author, text))
    in
    let decode (id, item_key, (post_time, author, text)) =
      Ok { id; item_key; post_time; author; text }
    in
    let rep = tup3 int string (tup3 float caqty_author string) in
    custom ~encode ~decode rep

  let insert =
    (tup3 string float (tup2 caqty_author string) ->. unit)
    @@ "INSERT INTO comments (item_key, post_time, anonymous, anon_id, \
        anon_name, text) VALUES (?,?,?,?,?,?)"

  let select_by_item =
    Caqti_type.(string ->* caqti_type)
    @@ "SELECT * FROM comments WHERE item_key IS ? ORDER BY post_time DESC"

  let count_by_item =
    Caqti_type.(string ->! int)
    @@ "SELECT COUNT(*) FROM comments WHERE item_key IS ?"

  let select_by_share =
    Caqti_type.(
      Caqti_request.param_type Image.Query.images_of_share ->* caqti_type)
    @@ {|
      SELECT * FROM comments
      WHERE item_key IN (
        SELECT items.key FROM shares
        INNER JOIN images_of_album ON images_of_album.album_id = shares.album_id
        INNER JOIN items ON items.key = images_of_album.image_key
        WHERE shares.key IS ?)
      ORDER BY post_time DESC |}

  let delete =
    Caqti_type.(tup2 int string ->. unit)
    @@ "DELETE FROM comments WHERE id IS ? AND anon_id IS ?"
end

let insert ~item_key ?(parent = None) ~body author
    (module Db : Caqti_lwt.CONNECTION) =
  let post_time = Unix.gettimeofday () in
  Db.exec Query.insert (item_key, post_time, (author, body))

let for_item ~item_key (module Db : Caqti_lwt.CONNECTION) =
  Db.collect_list Query.select_by_item item_key

let for_share ~share_key (module Db : Caqti_lwt.CONNECTION) =
  match%lwt Db.collect_list Query.select_by_share share_key with
  | Ok l -> Lwt.return l
  | Error err ->
      log.error (fun log -> log "%a" Caqti_error.pp err);
      Lwt.return []

let count_for_item ~item_key (module Db : Caqti_lwt.CONNECTION) =
  Db.find Query.count_by_item item_key

let delete ~id ~session_id (module Db : Caqti_lwt.CONNECTION) =
  Db.exec Query.delete (id, session_id)
