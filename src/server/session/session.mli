open Vif
open Types.Session

val middleware : (Caqti_miou.switch, (string, Cookie.error) result) Middleware.t

val renew_session_after_login :
  Context.t ->
  Types.Account.t ->
  (t, [ Caqti_error.call_or_retrieve | `Jsont of string ]) result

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

val with_session :
  ('a, 'b) Request.t ->
  Server.t ->
  (module Caqti_miou.CONNECTION) ->
  (t -> (Response.empty, Response.sent, unit) Response.t) ->
  ( (Response.empty, Response.sent, unit) Response.t,
    [> Caqti_error.call_or_retrieve ] )
  result

val with_user :
  fallback:('a -> 'b) -> Context.t -> 'a -> (Types.User.id -> 'b) -> 'b

val handle_with_user :
  fallback:('a -> 'b) -> Context.t -> 'a -> (Types.User.id -> 'b) -> 'b

val handle_with_user_or_unauthorized :
  Context.t ->
  'a ->
  (Types.User.id -> (Response.empty, Response.sent, unit) Response.t) ->
  (Response.empty, Response.sent, unit) Response.t

val handle_with_user_if_authorized :
  else_:(Context.t -> 'a) ->
  Context.t ->
  Context.t ->
  'b Model.Rights.action ->
  ('b Model.Rights.authorized -> 'a) ->
  'a

val handle_with_authorized_user_exn :
  Context.t ->
  Context.t ->
  'a Model.Rights.action ->
  ('a Model.Rights.authorized ->
  (Response.empty, Response.sent, unit) Response.t) ->
  (Response.empty, Response.sent, unit) Response.t
