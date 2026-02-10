type t = { parent_id : int; child_id : int }

module Schema : Table_intf.Schema

val insert :
  (module Caqti_miou.CONNECTION) ->
  t ->
  (int, [> Caqti_error.call_or_retrieve ]) result
