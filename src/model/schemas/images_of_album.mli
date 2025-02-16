val log : Dream.sub_log

type t = { album_id : int; image_key : string }

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  t ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

(* todo this should return images*)
val for_album :
  (module Caqti_lwt.CONNECTION) ->
  t ->
  (string list, [> Caqti_error.call_or_retrieve ]) result Lwt.t
