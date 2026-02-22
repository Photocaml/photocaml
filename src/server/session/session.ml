open Vif
open Types.Session
open Result.Infix
module Log = (val Config.sub_log "photocaml.session")

type response = (Response.empty, Response.sent, unit) Response.t

let new_id () = Mirage_crypto_rng.generate 24 |> Base64.encode_string

let new_label () =
  (* For public-facing usages and logs. Required for compatibility with Dream's
     sessions. *)
  Mirage_crypto_rng.generate 9 |> Base64.encode_string

let lifetime = 60 * 60 * 24 * 14 |> Float.of_int

let new_session =
  let default = A { id = ""; username = ""; shares = String.Set.empty } in
  fun ?(payload = default) db ->
    let id = new_id () in
    let label = new_label () in
    let expires_at = Unix.time () +. lifetime in
    let t = { id; label; expires_at; payload } in
    match Schemas.Session.insert t db with Error e -> Error e | Ok () -> Ok t

let csrf_token (config : Config.t) t =
  let token = t.label in
  let key = config.secret in
  Digestif.SHA256.hmac_string ~key token
  |> Digestif.SHA256.to_raw_string |> Base64url.encode_string

let get_shares t =
  match t.payload with R _ -> String.Set.empty | A { shares; _ } -> shares

(* Only useful for anonymous users *)
let add_share context t ~share_key =
  match t.payload with
  | R _ -> Ok ()
  | A ({ shares; _ } as a) ->
      let shares = String.Set.add share_key shares in
      Context.sql context
        (Schemas.Session.update_payload ~id:t.id (A { a with shares }))

(* Only useful for anonymous users *)
let update_username context t ~username =
  match t.payload with
  | R _ -> Ok ()
  | A a ->
      Context.sql context
        (Schemas.Session.update_payload ~id:t.id (A { a with username }))

let get_username t =
  match t.payload with R _ -> None | A { username; _ } -> Some username

let get_user context t =
  let open Result.Infix in
  match t.payload with
  | A anon -> Ok (Model.User.Anonymous { anon with id = t.id })
  | R id ->
      let+ account = Context.sql context (Model.Account.find_by_id ~id) in
      Model.User.Registered account

let user_is_signed_in t = match t.payload with A _ -> false | R _ -> true
let cookie_name = "id"
let csrf_cookie_name = "csrf"

let middleware =
  Vif.Middlewares.v ~name:"session_cookie" @@ fun request _target server _cfg ->
  Some (Cookie.get server request ~name:cookie_name)

let set_cookies config server request t =
  let open Response.Infix in
  let token = csrf_token config t in
  Cookie.set server request ~name:cookie_name t.id >>= fun () ->
  Cookie.set ~encrypt:false server request ~name:csrf_cookie_name token

let with_session config =
 fun request server db
     (f : t -> (Response.empty, Response.sent, unit) Response.t) ->
  let open Response.Infix in
  let set_cookies = set_cookies config server request in
  match Vif.Request.get middleware request with
  | None | Some (Error `Not_found) ->
      let+ t = new_session db in
      set_cookies t >>= fun () -> f t
  | Some (Error ce) ->
      Log.err (fun log -> log "Session cookie error: %a" Cookie.pp_error ce);
      let+ t = new_session db in
      set_cookies t >>= fun () -> f t
  | Some (Ok id) ->
      Log.debug (fun log -> log "Got session cookie: %S" id);
      let+ t = Schemas.Session.find_by_id id db in
      if t.expires_at <. Unix.time () then f t
      else begin
        let t =
          let* () = Schemas.Session.delete_by_id id db in
          new_session db
        in
        match t with
        | Error _ -> Vivif.empty_response `Internal_server_error
        | Ok t -> set_cookies t >>= fun () -> f t
      end

let renew_session_after_login context request { Model.Account.id; _ } =
  let config = Context.config context in
  let server = Context.server context in
  let session_id = (Context.session context).id in
  (* TODO: transfer shares ? *)
  let* () = Context.sql context (Schemas.Session.delete_by_id session_id) in
  let+ new_session = Context.sql context (new_session ~payload:(R id)) in
  set_cookies config server request new_session

let with_user ~fallback context (request : _ Request.t) f =
  let session = Context.session context in
  match get_user context session with
  | Ok user -> f user
  | Error _ -> fallback context request

let handle_with_user ~fallback context request f =
  with_user ~fallback context request f

let handle_with_user_or_unauthorized context request f =
  let fallback = fun _ _ -> Vivif.empty_response `Unauthorized in
  with_user ~fallback context request f

let handle_with_user_if_authorized ~else_ context request action f =
  let f user =
    let check = Model.Rights.check_policy context user action in
    match check with
    | Error _ | Ok None -> else_ context request
    | Ok (Some auth_infos) -> f auth_infos
  in
  with_user ~fallback:else_ context request f

let handle_with_authorized_user_exn context request action f =
  handle_with_user_if_authorized
    ~else_:(fun _ _ -> Vivif.empty_response `Unauthorized)
    context request action f
