open Types.Account

val t : t Caqti_type.t

type with_password = { account : t; password : Argon2.ID.encoded option }

module Schema : Table_intf.Schema

val find_by_id :
  (module Caqti_miou.CONNECTION) ->
  id:int ->
  (t, [> Caqti_error.call_or_retrieve ]) result

val find_by_username :
  (module Caqti_miou.CONNECTION) ->
  username:string ->
  (with_password option, [> Caqti_error.call_or_retrieve ]) result
(** Use only to perform authentication *)

val find_by_name :
  (module Caqti_miou.CONNECTION) ->
  name:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result

val find_by_email :
  (module Caqti_miou.CONNECTION) ->
  email:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result

val update_password :
  (module Caqti_miou.CONNECTION) ->
  id:int ->
  password:string option ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val create :
  (module Caqti_miou.CONNECTION) ->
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
  (t, [> Caqti_error.call_or_retrieve ]) result
