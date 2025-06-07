open Types.Comment

val log : Dream.sub_log

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  item_key:string ->
  post_time:float ->
  author:bool * string option * string option * int option ->
  body:string ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val for_item :
  item_key:string ->
  (module Caqti_lwt.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val for_share :
  share_key:string ->
  (module Caqti_lwt.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val count_for_item :
  item_key:string ->
  (module Caqti_lwt.CONNECTION) ->
  (int, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val delete :
  id:int ->
  session_id:string ->
  (module Caqti_lwt.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t
