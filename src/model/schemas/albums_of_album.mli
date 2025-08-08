val log : Dream.sub_log

type t = { parent_id : int; child_id : int }

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  t ->
  (int, [> Caqti_error.call_or_retrieve ]) result Lwt.t
