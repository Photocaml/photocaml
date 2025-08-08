open Types.Tag
module Schema : Table_intf.Schema

val find_tag :
  (module Caqti_lwt.CONNECTION) ->
  name:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_or_create :
  (module Caqti_lwt.CONNECTION) ->
  name:string ->
  (t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val tag_item :
  (module Caqti_lwt.CONNECTION) ->
  item_id:int ->
  for_item ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t
