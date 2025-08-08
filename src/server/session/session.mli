type t
type shares = String.Set.t

val of_request : Dream.request -> t
val add_share : t -> share_key:string -> unit Lwt.t
val get_shares : t -> shares
val update_username : t -> username:string -> unit Lwt.t

val get_user :
  t -> (Model.User.id, [> Caqti_error.call_or_retrieve ]) Lwt_result.t

val renew_session_after_login : Dream.request -> Model.Account.t -> unit Lwt.t
val user_is_signed_in : t -> bool

val with_user :
  fallback:(Dream.request -> 'a Lwt.t) ->
  Dream.request ->
  (Model.User.id -> 'a Lwt.t) ->
  'a Lwt.t

val handle_with_user :
  fallback:(Dream.request -> 'a Lwt.t) ->
  Dream.request ->
  (Model.User.id -> 'a Lwt.t) ->
  'a Lwt.t

val handle_with_user_or_unauthorized :
  Dream.request ->
  (Model.User.id -> Dream.response Lwt.t) ->
  Dream.response Lwt.t

val handle_with_user_if_authorized :
  else_:(Dream.request -> 'b Lwt.t) ->
  Dream.request ->
  'a Model.Rights.action ->
  ('a Model.Rights.authorized -> 'b Lwt.t) ->
  'b Lwt.t

val handle_with_authorized_user_exn :
  Dream.request ->
  'a Model.Rights.action ->
  ('a Model.Rights.authorized -> Dream.response Lwt.t) ->
  Dream.response Lwt.t
