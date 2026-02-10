open Types.Album

val t : t Caqti_type.t

module Schema : Table_intf.Schema

val insert :
  (module Caqti_miou.CONNECTION) ->
  uuid:Uuidm.t ->
  owner:int ->
  is_local:bool ->
  kind:kind ->
  parent_id:int option ->
  device_id:Uuidm.t option ->
  name:string ->
  description:string option ->
  featured_item_id:int option ->
  path_in_library:Fpath.t option ->
  (t, [> Caqti_error.call_or_retrieve ]) result

val find_by_path :
  (module Caqti_miou.CONNECTION) ->
  Fpath.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result

val find_by_uuid :
  (module Caqti_miou.CONNECTION) ->
  uuid:Uuidm.t ->
  (t, [> Caqti_error.call_or_retrieve ]) result

val find_by_device_id_and_owner :
  (module Caqti_miou.CONNECTION) ->
  device_id:Uuidm.t ->
  Types.Account.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result

val find_for_device_by_name_and_owner :
  (module Caqti_miou.CONNECTION) ->
  name:string ->
  owner_id:int ->
  (t list, [> Caqti_error.call_or_retrieve ]) result

val update_device_id :
  album_id:int ->
  device_id:Uuidm.t ->
  (module Caqti_miou.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val update_featured_item :
  album_id:int ->
  item_uuid:Uuidm.t ->
  (module Caqti_miou.CONNECTION) ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val of_user :
  owner_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result
