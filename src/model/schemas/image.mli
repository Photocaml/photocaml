open Types.Image

val log : Dream.sub_log
val t : t Caqti_type.t

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  t ->
  (int, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val update :
  (module Caqti_lwt.CONNECTION) ->
  t ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val images_of_share :
  (module Caqti_lwt.CONNECTION) ->
  key:string ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val images_of_album :
  (module Caqti_lwt.CONNECTION) ->
  album_id:int ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_path :
  (module Caqti_lwt.CONNECTION) ->
  path:Fpath.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_key :
  (module Caqti_lwt.CONNECTION) ->
  uuid:Uuidm.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val is_image_of_share :
  image_key:string ->
  Share.t ->
  (module Caqti_lwt.CONNECTION) ->
  (bool, [> Caqti_error.call_or_retrieve ]) result Lwt.t
