let log = Config.sub_log "photocaml.model.account"

type quota = Unlimited | Mb of int

type t = {
  id : int;
  active : bool;
  username : string;
  email : string option;
  email_verified : float option;
  date_created : float;
  quota : quota;
}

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

let validate_username =
  let f = Re.execp @@ Re.Pcre.regexp "^[a-zA-Z0-9_-]{3,15}$" in
  fun name -> if f name then Ok name else Error `Invalid_username

let validate_password =
  let f pass = String.length pass >= 16 in
  fun pass -> if f pass then Ok pass else Error `Invalid_password

let validate_email =
  let f mail = Emile.address_of_string mail |> Result.is_ok in
  fun mail -> if f mail then Ok mail else Error `Invalid_email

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
    (t6 bool string octets (option string) (option float) float ->! int)
    @@ "INSERT INTO accounts (active, username, password, email, \
        email_verified, date_created) VALUES (?,?,?,?,?,?) RETURNING id"

  let select_by_name =
    "SELECT * FROM accounts WHERE username IS ?" |> string ->? caqti_type

  let select_by_email =
    "SELECT * FROM accounts WHERE email IS ?" |> string ->? caqti_type

  let select_by_id =
    "SELECT * FROM accounts WHERE id IS ?" |> int ->! caqti_type
end

let create (module Db : Caqti_lwt.CONNECTION) ?(active = true) ~username ~email
    ?email_verified ~password () =
  let open Lwt_result.Syntax in
  Utils.Error_handling.lwt_log_caqti_error log
  @@
  let* username = Lwt.return @@ validate_username username in
  let* () =
    let* result = Db.find_opt Query.select_by_name username in
    match result with
    | None -> Lwt_result.return ()
    | Some _ -> Lwt_result.fail `Existing_username
  in
  let* () =
    match email with
    | Some email -> (
        let* email = Lwt.return @@ validate_email email in
        let* result = Db.find_opt Query.select_by_email email in
        match result with
        | None -> Lwt_result.return ()
        | Some _ -> Lwt_result.fail `Existing_email)
    | None -> Lwt_result.return ()
  in
  let* pwd = Lwt.return @@ validate_password password in
  let salt = Mirage_crypto_rng.generate 16 in
  let* encoded =
    let open Argon2 in
    let hash_len = 32 in
    let t_cost (* minimum number of iterations *) = 2 in
    let m_cost (* minimum amount of memory *) = 19456 in
    let parallelism (* degree of parallelism *) = 1 in
    let salt_len = String.length salt in
    let encoded_len =
      encoded_len ~t_cost ~m_cost ~parallelism ~salt_len ~hash_len ~kind:ID
    in
    let result =
      ID.hash_encoded ~t_cost ~m_cost ~parallelism ~pwd ~salt ~hash_len
        ~encoded_len
    in
    Lwt.return @@ Result.map_err (fun err -> `Argon2_error err) result
  in
  let date_created = Unix.time () in
  let+ id =
    Db.find Query.insert
      ( active,
        username,
        Marshal.to_string encoded [],
        email,
        email_verified,
        date_created )
  in
  log.info (fun log -> log "Succesfully created new user: %S" username);
  { id; active; username; email; email_verified; date_created; quota = Mb 4096 }

let check_auth (module Db : Caqti_lwt.CONNECTION) ~username ~pwd =
  let open Lwt_result.Syntax in
  let* user = Db.find_opt Query.select_by_name username in
  match user with
  | None -> Lwt_result.fail `Unknown_user
  | Some { password = encoded; account } -> (
      match Argon2.ID.verify ~encoded ~pwd with
      | Ok true -> Lwt_result.return account
      | Ok false -> Lwt_result.fail `Incorrect_password
      | Error err -> Lwt_result.fail (`Argon2_error err))

let get_by_id (module Db : Caqti_lwt.CONNECTION) ~id =
  let open Lwt_result.Syntax in
  let+ { account; _ } = Db.find Query.select_by_id id in
  account
