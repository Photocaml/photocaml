open Types.Account

let log = Config.sub_log "photocaml.model.account"

type with_password = { account : t; password : Argon2.ID.encoded }

module Schema = struct
  let table =
    {| CREATE TABLE accounts (
      id INTEGER PRIMARY KEY,
      active BOOLEAN DEFAULT true,
      username VARCHAR(255) UNIQUE,
      password BLOB,
      email VARCHAR(255) DEFAULT NULL UNIQUE,
      email_verified FLOAT DEFAULT NULL,
      date_created FLOAT,
      quota_mb INTEGER DEFAULT 4096 ) |}

  let migrations = Int_map.(empty |> add 2 Migration.Builder.(empty >> table))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let quota =
    let encode = function Unlimited -> Ok 0 | Mb mb -> Ok mb in
    let decode = function 0 -> Ok Unlimited | mb -> Ok (Mb mb) in
    let rep = int in
    custom ~encode ~decode rep

  let caqti_type =
    let encode
        {
          account =
            { id; active; username; email; email_verified; date_created; quota };
          password;
        } =
      Ok
        ( id,
          active,
          username,
          Marshal.to_string password [],
          email,
          email_verified,
          date_created,
          quota )
    in
    let decode
        ( id,
          active,
          username,
          password,
          email,
          email_verified,
          date_created,
          quota ) =
      let password : Argon2.ID.encoded = Marshal.from_string password 0 in
      Ok
        {
          account =
            { id; active; username; email; email_verified; date_created; quota };
          password;
        }
    in
    let rep =
      t8 int bool string octets (option string) (option float) float quota
    in
    custom ~encode ~decode rep

  let without_password =
    let encode _ = failwith "Only for decoding" in
    let decode
        ( id,
          active,
          username,
          _password,
          email,
          email_verified,
          date_created,
          quota ) =
      Ok { id; active; username; email; email_verified; date_created; quota }
    in
    let rep =
      t8 int bool string octets (option string) (option float) float quota
    in
    custom ~encode ~decode rep

  let insert =
    (* TODO should we enforce validation via types ? *)
    (t7 bool string octets (option string) (option float) float quota ->! int)
    @@ "INSERT INTO accounts (active, username, password, email, \
        email_verified, date_created, quota_mb) VALUES (?,?,?,?,?,?,?) \
        RETURNING id"

  let select_by_name =
    "SELECT * FROM accounts WHERE username IS ?" |> string ->? caqti_type

  let select_by_email =
    "SELECT * FROM accounts WHERE email IS ?" |> string ->? without_password

  let select_by_id =
    "SELECT * FROM accounts WHERE id IS ?" |> int ->! without_password
end

let t = Query.without_password

let find_by_id (module Db : Caqti_lwt.CONNECTION) ~id =
  Db.find Query.select_by_id id

let find_by_username (module Db : Caqti_lwt.CONNECTION) ~username =
  Db.find_opt Query.select_by_name username

let find_by_email (module Db : Caqti_lwt.CONNECTION) ~email =
  Db.find_opt Query.select_by_email email

let create (module Db : Caqti_lwt.CONNECTION) ~active ~username ~password ~email
    ~email_verified ~date_created ~quota =
  let open Lwt_result.Syntax in
  let+ id =
    Db.find Query.insert
      (active, username, password, email, email_verified, date_created, quota)
  in
  { id; active; username; email; email_verified; date_created; quota }
