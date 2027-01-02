open Types.Comment
module Schema : Table_intf.Schema

val insert :
  (module Caqti_miou.CONNECTION) ->
  item_id:int option ->
  parent_id:int option ->
  uuid:Uuidm.t ->
  album_id:int ->
  share_id:int option ->
  post_time:float ->
  author:bool * string option * string option * int option ->
  reaction:string option ->
  body:string option ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) result

val by_id :
  (module Caqti_miou.CONNECTION) ->
  id:int ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) result

val by_uuid :
  Uuidm.t ->
  (module Caqti_miou.CONNECTION) ->
  (Types.Comment.t, [> Caqti_error.call_or_retrieve ]) result

val for_item :
  item_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result

val for_share :
  share_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result

val for_album :
  album_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result

val total_count_for_item :
  item_id:int ->
  album_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (int, [> Caqti_error.call_or_retrieve ]) result

val count_for_item :
  item_id:int ->
  share_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (int, [> Caqti_error.call_or_retrieve ]) result

val delete :
  id:int ->
  (module Caqti_miou.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val user_reactions :
  item_id:int ->
  album_id:int ->
  share_id:int option ->
  anon_id:string option ->
  user_id:int option ->
  (module Caqti_miou.CONNECTION) ->
  (Types.Comment.t option, [> Caqti_error.call_or_retrieve ]) result
