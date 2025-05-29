val log : Dream.sub_log

type t = {
  id : int;
  uuid : string;  (** Warning: these should not be used for authorization. *)
  owner : int option;
  name : string;
  description : string;
  source_path : Fpath.t option;
  path_in_library : Fpath.t option;
}

val t : t Caqti_type.t

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  uuid:string ->
  owner:int option ->
  name:string ->
  description:string ->
  path:Fpath.t option ->
  path_in_library:Fpath.t option ->
  (t, [> Caqti_error.call_or_retrieve ]) Lwt_result.t

val find_by_path :
  (module Caqti_lwt.CONNECTION) ->
  Fpath.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val find_by_uuid :
  (module Caqti_lwt.CONNECTION) ->
  uuid:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t
