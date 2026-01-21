include Types.Account
open Schemas.Account

let log = Config.sub_log "photocaml.model.account"

module Log = (val log)

let default_quota = Mb 4096 (* TODO make configurable*)
let valid_username_regex = "^[a-zA-Z0-9_\\-]{3,15}$"

let validate_username =
  let f = Re.execp @@ Re.Pcre.regexp valid_username_regex in
  fun name -> if f name then Ok name else Error `Invalid_username

let validate_password =
  let f pass = String.length pass >= 16 in
  fun pass -> if f pass then Ok pass else Error `Invalid_password

let validate_email =
  let f mail = Emile.address_of_string mail |> Result.is_ok in
  fun mail -> if f mail then Ok mail else Error `Invalid_email

let validate_and_hash_password password =
  let open Lwt_result.Syntax in
  let open Argon2 in
  let* pwd = Lwt.return @@ validate_password password in
  let salt = Mirage_crypto_rng.generate 16 in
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
    |> Result.map (fun encoded -> Marshal.to_string encoded [])
  in
  Lwt.return @@ Result.map_err (fun err -> `Argon2_error err) result

let create ~config db ?(active = true) ~username ~local ~is_admin ~email
    ?email_verified ~password () =
  let open Lwt_result.Syntax in
  Utils.Error_handling.lwt_log_caqti_error log
  @@
  let* name = Lwt.return @@ validate_username username in
  let* () =
    match email with
    | Some email -> (
        let* email = Lwt.return @@ validate_email email in
        let* result = find_by_email db ~email in
        match result with
        | None -> Lwt_result.return ()
        | Some _ -> Lwt_result.fail `Existing_email)
    | None -> Lwt_result.return ()
  in
  let* password =
    match password with
    | None -> Lwt.return (Ok None)
    | Some password ->
        validate_and_hash_password password |> Lwt_result.map Option.some
  in
  let* () =
    let* result = find_by_name db ~name in
    match result with
    | None -> Lwt_result.return ()
    | Some user -> Lwt_result.fail (`Existing_user user)
  in
  let date_created = Unix.time () in
  let uuid =
    Uuidm.new_random_uuid_v7 ~deterministic:(Config.is_deterministic config) ()
  in
  let+ user =
    create db ~uuid ~active ~username ~is_local:local ~is_admin ~password ~email
      ~email_verified ~date_created ~quota:default_quota
  in
  Log.info (fun log -> log "Successfully created new user: %S" user.username);
  user

let change_password user ~password db =
  let open Lwt_result.Syntax in
  let* password = validate_and_hash_password password in
  update_password db ~id:user.id ~password:(Some password)

let check_auth db ~username ~pwd =
  let open Lwt_result.Syntax in
  let* user = find_by_username db ~username in
  match user with
  | None -> Lwt_result.fail `Unknown_user
  | Some { password = None; _ } -> Lwt_result.fail `Incorrect_password
  | Some { password = Some encoded; account } -> (
      match Argon2.ID.verify ~encoded ~pwd with
      | Ok true -> Lwt_result.return account
      | Ok false -> Lwt_result.fail `Incorrect_password
      | Error err -> Lwt_result.fail (`Argon2_error err))

let find_by_id db ~id = find_by_id db ~id
let find_by_name db ~name = find_by_name db ~name
