open Types.Account
module Log = (val Config.sub_log "photocaml.model.account")

type with_password = { account : t; password : Argon2.ID.encoded option }

module Schema = struct
  let table =
    {| CREATE TABLE accounts (
      id INTEGER PRIMARY KEY,
      uuid BLOB UNIQUE NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      username VARCHAR(255) NOT NULL UNIQUE,
      is_local BOOLEAN NOT NULL DEFAULT false,
      is_admin  BOOLEAN NOT NULL DEFAULT false,
      password BLOB DEFAULT NULL,
      email VARCHAR(255) DEFAULT NULL UNIQUE,
      email_verified FLOAT DEFAULT NULL,
      date_created FLOAT NOT NULL,
      quota_mb INTEGER NOT NULL DEFAULT 4096 ) |}

  let migrations = Int_map.(empty |> add 0 Migration.Builder.(empty >> table))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let quota =
    let encode = function Unlimited -> Ok 0 | Mb mb -> Ok mb in
    let decode = function 0 -> Ok Unlimited | mb -> Ok (Mb mb) in
    let rep = int in
    custom ~encode ~decode rep

  let typ_v1 =
    let open Caqti_type.Std in
    t11 int octets bool string bool bool (option octets) (option string)
      (option float) float quota

  let caqti_type =
    let encode
        {
          account =
            {
              id;
              uuid;
              active;
              username;
              is_local;
              is_admin;
              email;
              email_verified;
              date_created;
              quota;
            };
          password;
        } =
      Ok
        ( id,
          Uuidm.to_binary_string uuid,
          active,
          username,
          is_local,
          is_admin,
          Option.map (fun password -> Marshal.to_string password []) password,
          email,
          email_verified,
          date_created,
          quota )
    in
    let decode
        ( id,
          uuid,
          active,
          username,
          is_local,
          is_admin,
          password,
          email,
          email_verified,
          date_created,
          quota ) =
      let uuid =
        Uuidm.of_binary_string uuid
        |> Option.get_exn_or "Invalid UUID in database"
      in
      let password : Argon2.ID.encoded option =
        Option.map (fun password -> Marshal.from_string password 0) password
      in
      Ok
        {
          account =
            {
              id;
              uuid;
              active;
              username;
              is_local;
              is_admin;
              email;
              email_verified;
              date_created;
              quota;
            };
          password;
        }
    in
    custom ~encode ~decode typ_v1

  let without_password =
    let encode _ = failwith "Only for decoding" in
    let decode
        ( id,
          uuid,
          active,
          username,
          is_local,
          is_admin,
          _password,
          email,
          email_verified,
          date_created,
          quota ) =
      let uuid =
        Uuidm.of_binary_string uuid
        |> Option.get_exn_or "Invalid UUID in database"
      in
      Ok
        {
          id;
          uuid;
          active;
          username;
          is_local;
          is_admin;
          email;
          email_verified;
          date_created;
          quota;
        }
    in
    let rep = typ_v1 in
    custom ~encode ~decode rep

  let insert =
    (* TODO should we enforce validation via types ? *)
    t10 octets bool string bool bool (option octets) (option string)
      (option float) float quota
    ->! int
    @@ "INSERT INTO accounts (uuid,active, username, is_local, is_admin, \
        password, email, email_verified, date_created, quota_mb) VALUES \
        (?,?,?,?,?,?,?,?,?,?) RETURNING id"

  let select_by_name =
    "SELECT * FROM accounts WHERE username IS ?" |> string ->? caqti_type

  let select_by_name_no_password =
    "SELECT * FROM accounts WHERE username IS ?" |> string ->? without_password

  let select_by_email =
    "SELECT * FROM accounts WHERE email IS ?" |> string ->? without_password

  let select_by_id =
    "SELECT * FROM accounts WHERE id IS ?" |> int ->! without_password

  let update_password =
    "UPDATE accounts SET password = $2 WHERE id IS $1"
    |> t2 int (option octets) ->. unit
end

let t = Query.without_password

let find_by_id (module Db : Caqti_miou.CONNECTION) ~id =
  Db.find Query.select_by_id id

let find_by_username (module Db : Caqti_miou.CONNECTION) ~username =
  Db.find_opt Query.select_by_name username

let find_by_name (module Db : Caqti_miou.CONNECTION) ~name =
  Db.find_opt Query.select_by_name_no_password name

let find_by_email (module Db : Caqti_miou.CONNECTION) ~email =
  Db.find_opt Query.select_by_email email

let update_password (module Db : Caqti_miou.CONNECTION) ~id ~password =
  Db.exec Query.update_password (id, password)

let create (module Db : Caqti_miou.CONNECTION) ~uuid ~active ~username ~is_local
    ~is_admin ~password ~email ~email_verified ~date_created ~quota =
  let open Result.Infix in
  let+ id =
    let uuid = Uuidm.to_binary_string uuid in
    Db.find Query.insert
      ( uuid,
        active,
        username,
        is_local,
        is_admin,
        password,
        email,
        email_verified,
        date_created,
        quota )
  in
  {
    id;
    uuid;
    active;
    username;
    is_local;
    is_admin;
    email;
    email_verified;
    date_created;
    quota;
  }
