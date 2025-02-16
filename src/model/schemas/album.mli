val log : Dream.sub_log

type t = {
  id : int;
  name : string;
  description : string;
  source_path : Fpath.t;
  path_in_library : Fpath.t;
}

val t : t Caqti_type.t

module Schema : Table_intf.Schema

val insert :
  (module Caqti_lwt.CONNECTION) ->
  name:string ->
  description:string ->
  path:Fpath.t ->
  path_in_library:Fpath.t ->
  (t, [> Caqti_error.call_or_retrieve ]) Lwt_result.t

val find_by_path :
  (module Caqti_lwt.CONNECTION) ->
  Fpath.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t
