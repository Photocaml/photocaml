open Types.Account

val log : Dream.sub_log
val t : t Caqti_type.t

type with_password = { account : t; password : Argon2.ID.encoded option }

module Schema : Table_intf.Schema

val find_by_id :
  (module Caqti_lwt.CONNECTION) ->
  id:int ->
  (t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_username :
  (module Caqti_lwt.CONNECTION) ->
  username:string ->
  (with_password option, [> Caqti_error.call_or_retrieve ]) result Lwt.t
(** Use only to perform authentication *)

val find_by_name :
  (module Caqti_lwt.CONNECTION) ->
  name:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_email :
  (module Caqti_lwt.CONNECTION) ->
  email:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val update_password :
  (module Caqti_lwt.CONNECTION) ->
  id:int ->
  password:string option ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val create :
  (module Caqti_lwt.CONNECTION) ->
  uuid:Uuidm.t ->
  active:bool ->
  username:string ->
  is_local:bool ->
  is_admin:bool ->
  password:string option ->
  email:string option ->
  email_verified:float option ->
  date_created:float ->
  quota:quota ->
  (t, [> Caqti_error.call_or_retrieve ]) result Lwt.t
