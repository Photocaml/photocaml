open Types.Comment

val log : Dream.sub_log

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  item_id:int option ->
  parent_id:int option ->
  uuid:Uuidm.t ->
  album_id:int ->
  share_id:int option ->
  post_time:float ->
  author:bool * string option * string option * int option ->
  reaction:string option ->
  body:string option ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val by_id :
  (module Caqti_lwt.CONNECTION) ->
  id:int ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) Lwt_result.t

val by_uuid :
  Uuidm.t ->
  (module Caqti_lwt.CONNECTION) ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) Lwt_result.t

val for_item :
  item_id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val for_share :
  share_id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val for_album :
  album_id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val total_count_for_item :
  item_id:int ->
  album_id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (int, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val count_for_item :
  item_id:int ->
  share_id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (int, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val delete :
  id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val user_reactions :
  item_id:int ->
  album_id:int ->
  share_id:int option ->
  anon_id:string option ->
  user_id:int option ->
  (module Caqti_lwt.CONNECTION) ->
  (Types.Comment.t option, [> Caqti_error.call_or_retrieve ]) Lwt_result.t
