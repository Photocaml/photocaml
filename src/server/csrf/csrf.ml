let token_header = "X-CSRF-Token"

let middleware : (unit, string) Vif.Middleware.t =
  let open Vif in
  Middlewares.v ~name:"csrf" @@ fun request _target _server _cfg ->
  Headers.get (Request.headers_of_request request) token_header

let get_token (context : Context.t) =
  let session = Context.session context in
  let token = session.label in
  let key = (Context.config context).secret in
  Digestif.SHA256.hmac_string ~key token |> Digestif.SHA256.to_hex

let verify_token (context : Context.t) token =
  let token' = get_token context in
  if String.equal token token' then Ok () else Error `Incorrect_token

let check_csrf_header context request =
  match Vif.Request.get middleware request with
  | None -> Error `Missing_token
  | Some token -> verify_token context token
