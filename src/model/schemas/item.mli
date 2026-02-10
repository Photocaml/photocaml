type t = {
  id : int option;
  uuid : Uuidm.t;
  owner_id : int;
  primary_album_id : int option;
  kind : Types.Item.kind;
  date_taken : float;
  date_taken_offset : int;
  title : string;
  description : string option;
  source : Types.Item.source;
  metadata : Types.Metadata.t;
}

val t : t Caqti_type.t
val to_item : t * Types.Account.t * Types.Album.t option -> Types.Item.t

module Schema : Table_intf.Schema

val insert :
  (module Caqti_miou.CONNECTION) ->
  t ->
  (Types.Item.t, [> Caqti_error.call_or_retrieve ]) result

val update :
  (module Caqti_miou.CONNECTION) ->
  Types.Item.t ->
  (unit, [> Caqti_error.call_or_retrieve ]) result

val images_of_share :
  (module Caqti_miou.CONNECTION) ->
  key:Uuidm.t ->
  (Types.Item.t list, [> Caqti_error.call_or_retrieve ]) result

val images_of_album :
  (module Caqti_miou.CONNECTION) ->
  album_id:int ->
  (Types.Item.t list, [> Caqti_error.call_or_retrieve ]) result

val find_by_id :
  (module Caqti_miou.CONNECTION) ->
  id:int ->
  (Types.Item.t, [> Caqti_error.call_or_retrieve ]) result

val find_by_path :
  (module Caqti_miou.CONNECTION) ->
  path:Fpath.t ->
  (Types.Item.t option, [> Caqti_error.call_or_retrieve ]) result

val find_by_key :
  (module Caqti_miou.CONNECTION) ->
  uuid:Uuidm.t ->
  (Types.Item.t option, [> Caqti_error.call_or_retrieve ]) result

val find_by_key' :
  (module Caqti_miou.CONNECTION) ->
  uuid:Uuidm.t ->
  (Types.Item.t, [> Caqti_error.call_or_retrieve ]) result

val find_by_owner :
  owner_id:int ->
  ?excluded_album:int ->
  ?limit:int ->
  offset:int ->
  (module Caqti_miou.CONNECTION) ->
  (Types.Item.t list, [> Caqti_error.call_or_retrieve ]) result

val is_image_of_share :
  image_id:int ->
  Share.t ->
  (module Caqti_miou.CONNECTION) ->
  (bool, [> Caqti_error.call_or_retrieve ]) result

val image_exists_in_primary_album :
  name:string ->
  album_id:int ->
  (module Caqti_miou.CONNECTION) ->
  (bool, [> Caqti_error.call_or_retrieve ]) result
