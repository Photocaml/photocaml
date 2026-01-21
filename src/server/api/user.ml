module S = Session
module Log = (val Dream.sub_log "photocaml.api.comment")

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list (pair string string) fmt fields

let signup ~config request =
  let%lwt result =
    match%lwt Dream.form request with
    | `Ok [ ("f_invite_code", invite_code) ]
      when not (Config.valid_invite config invite_code) ->
        Lwt_result.ok @@ Dream.empty `Unauthorized
    | `Ok
        [
          ("f_invite_code", _);
          ("f_password", password);
          ("f_username", username);
        ] ->
        (* TODO *)
        Log.info (fun log ->
            log ~request "New account: %S %S" username
              (String.make (String.length password) '*'));
        Lwt_result.ok @@ Dream.empty `Unauthorized
    | `Ok l ->
        Log.debug (fun log ->
            log "Post: unexpected post fields:\n%a" pp_fields l);
        Lwt_result.ok @@ Dream.empty `Bad_Request
    | _ -> Lwt_result.ok @@ Dream.empty `Bad_Request
  in
  match result with
  | Ok r -> Lwt.return r
  | Error (`Share_key_does_not_exists | `No_key_in_session) ->
      Log.err (fun log -> log "Failed to get or verify share key.");
      Dream.empty `Unauthorized
  | Error (#Caqti_error.call_or_retrieve as err) ->
      Log.err (fun log -> log "Caqti error: %a" Caqti_error.pp err);
      Dream.empty `Bad_Request

let sign_in ~config:_ request =
  let open Lwt.Syntax in
  let* must_check_csrf =
    let csrf_token = Dream.header request "X-CSRF-Token" in
    match%lwt
      Option.map_or ~default:(Lwt.return `Invalid)
        (Dream.verify_csrf_token request)
        csrf_token
    with
    | `Ok -> Lwt.return false
    | _ -> Lwt.return true
  in
  match%lwt Dream.form ~csrf:must_check_csrf request with
  | `Ok [ ("f_password", pwd); ("f_username", username) ] -> (
      match%lwt Dream.sql request (Model.Account.check_auth ~username ~pwd) with
      | Ok account ->
          (* Succesful authentification, we create a new session *)
          (* https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html#renew-the-session-id-after-any-privilege-level-change *)
          let* () = Session.renew_session_after_login request account in
          Dream.redirect ~status:`See_Other request "/"
      | Error `Incorrect_password ->
          Log.info (fun log -> log "Wrong password");
          Dream.empty `Unauthorized
      | _ ->
          Log.info (fun log -> log "Bad form fields");
          Dream.empty `Unauthorized)
  | `Invalid_token _ ->
      Log.info (fun log -> log "Invalid CSRF token");
      Dream.empty `Bad_Request
  | _ ->
      Log.info (fun log -> log "Bad form fields");
      Dream.empty `Bad_Request

let sign_out ~config:_ request =
  let open Lwt.Syntax in
  let session = Session.of_request request in
  let* () =
    if Session.user_is_signed_in session then Dream.invalidate_session request
    else Lwt.return_unit
  in
  Dream.redirect ~status:`See_Other request "/"
