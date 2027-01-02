open Types.Session
module Schema : Table_intf.Schema

val insert :
  t ->
  (module Caqti_miou.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val delete_by_id :
  string ->
  (module Caqti_miou.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val find_by_id :
  string ->
  (module Caqti_miou.CONNECTION) ->
  (t, [> Caqti_error.call_or_retrieve ]) result

val update_payload :
  id:string ->
  payload ->
  (module Caqti_miou.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve | `Jsont of string ]) result
