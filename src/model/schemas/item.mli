val log : Dream.sub_log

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
  (module Caqti_lwt.CONNECTION) ->
  t ->
  (Types.Item.t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val update :
  (module Caqti_lwt.CONNECTION) ->
  Types.Item.t ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val images_of_share :
  (module Caqti_lwt.CONNECTION) ->
  key:Uuidm.t ->
  (Types.Item.t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val images_of_album :
  (module Caqti_lwt.CONNECTION) ->
  album_id:int ->
  (Types.Item.t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_id :
  (module Caqti_lwt.CONNECTION) ->
  id:int ->
  (Types.Item.t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_path :
  (module Caqti_lwt.CONNECTION) ->
  path:Fpath.t ->
  (Types.Item.t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_key :
  (module Caqti_lwt.CONNECTION) ->
  uuid:Uuidm.t ->
  (Types.Item.t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_key' :
  (module Caqti_lwt.CONNECTION) ->
  uuid:Uuidm.t ->
  (Types.Item.t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_owner :
  owner_id:int ->
  ?excluded_album:int ->
  ?limit:int ->
  offset:int ->
  (module Caqti_lwt.CONNECTION) ->
  (Types.Item.t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val is_image_of_share :
  image_id:int ->
  Share.t ->
  (module Caqti_lwt.CONNECTION) ->
  (bool, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val image_exists_in_primary_album :
  name:string ->
  album_id:int ->
  (module Caqti_lwt.CONNECTION) ->
  (bool, [> Caqti_error.call_or_retrieve ]) result Lwt.t
