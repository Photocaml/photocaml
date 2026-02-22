open Vif
open Types.Session

val middleware : (Caqti_miou.switch, (string, Cookie.error) result) Middleware.t
val csrf_token : Config.t -> t -> string

val renew_session_after_login :
  Context.t ->
  ('a, 'b) Request.t ->
  Types.Account.t ->
  ( (Response.empty, Response.empty, unit) Response.t,
    [> Caqti_error.call_or_retrieve | `Jsont of string ] )
  result

val get_shares : t -> String.Set.t

val add_share :
  Context.t ->
  t ->
  share_key:string ->
  (unit, [ Caqti_error.call_or_retrieve | `Jsont of string ]) result

val update_username :
  Context.t ->
  t ->
  username:string ->
  ( unit,
    [ Caqti_error.connect | Caqti_error.call_or_retrieve | `Jsont of string ]
  )
  result

val get_username : t -> string option

val get_user :
  Context.t ->
  t ->
  (Types.User.id, [ Caqti_error.call_or_retrieve | `Jsont of string ]) result

val user_is_signed_in : t -> bool

type response = (Response.empty, Response.sent, unit) Response.t

val with_session :
  Config.t ->
  ('a, 'b) Request.t ->
  Server.t ->
  (module Caqti_miou.CONNECTION) ->
  (t -> response) ->
  (response, [> Caqti_error.call_or_retrieve ]) result

val with_user :
  fallback:(Context.t -> ('t, 'v) Request.t -> response) ->
  Context.t ->
  ('t, 'v) Request.t ->
  (Types.User.id -> response) ->
  response

val handle_with_user :
  fallback:(Context.t -> ('t, 'v) Request.t -> response) ->
  Context.t ->
  ('t, 'v) Request.t ->
  (Types.User.id -> response) ->
  response

val handle_with_user_or_unauthorized :
  Context.t -> _ Request.t -> (Types.User.id -> response) -> response

val handle_with_user_if_authorized :
  else_:(Context.t -> ('t, 'v) Request.t -> response) ->
  Context.t ->
  ('t, 'v) Request.t ->
  'b Model.Rights.action ->
  ('b Model.Rights.authorized -> response) ->
  response

val handle_with_authorized_user_exn :
  Context.t ->
  _ Request.t ->
  'a Model.Rights.action ->
  ('a Model.Rights.authorized -> response) ->
  response
