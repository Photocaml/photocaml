open Vif
open Result.Infix
module S = Session
module Log = (val Config.sub_log "photocaml.api.comment")

let pp_fields fmt (fields : (string * string) list) =
  let open Format in
  pp_print_list (pair string string) fmt fields

(* let signup ~config request =
  let%lwt result =
    match%lwt Dream.form request with
    | `Ok [ ("f_invite_code", invite_code) ]
      when not (Config.valid_invite config invite_code) ->
        Ok (Vivif.empty `Unauthorized)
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
        Ok (Vivif.empty `Unauthorized)
    | `Ok l ->
        Log.debug (fun log ->
            log "Post: unexpected post fields:\n%a" pp_fields l);
        Lwt_result.ok @@ Dream.empty `Bad_Request
    | _ -> Ok (Vivif.empty `Bad_request)
  in
  match result with
  | Ok r -> Lwt.return r
  | Error (`Share_key_does_not_exists | `No_key_in_session) ->
      Log.err (fun log -> log "Failed to get or verify share key.");
      Vivif.empty `Unauthorized
  | Error (#Caqti_error.call_or_retrieve as err) ->
      Log.err (fun log -> log "Caqti error: %a" Caqti_error.pp err);
      Vivif.empty `Bad_request *)

type sign_in_form = {
  csrf_token : string option;
  username : string;
  password : string;
}

let sign_in_form =
  let open Multipart_form in
  let fn csrf_token username password = { csrf_token; username; password } in
  record fn |? field "csrf_token" string |+ field "username" string
  |+ field "password" string |> sealr

let sign_in context request _cfg =
  Result.get_lazy (function
    | `Incorrect_password | `Unknown_user -> Vivif.empty_response `Unauthorized
    | _ -> Vivif.empty_response `Bad_request)
  @@
  let* { csrf_token; username; password } : sign_in_form =
    Request.of_multipart_form request
  in
  let* () =
    let token =
      match csrf_token with
      | None -> Request.get Csrf.middleware request
      | token -> token
    in
    match token with
    | None -> Error `Missing_csrf_token
    | Some token -> Csrf.verify_token context token
  in
  let* account =
    Context.sql context (Model.Account.check_auth ~username ~password)
  in
  (* Succesful authentification, we create a new session *)
  (* https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html#renew-the-session-id-after-any-privilege-level-change *)
  let+ response = Session.renew_session_after_login context request account in
  let open Response.Syntax in
  let* () = response in
  let* () = Response.empty in
  Vif.Response.redirect_to ~with_get:true request Uri.(rel /? nil)

(*
let sign_out ~config:_ request =
  let open Lwt.Syntax in
  let session = Session.of_request request in
  let* () =
    if Session.user_is_signed_in session then Dream.invalidate_session request
    else Lwt.return_unit
  in
  Dream.redirect ~status:`See_Other request "/"
*)
