open Types

type t = {
  id : int option;
  key : Uuidm.t;
  created_on : float;
  enabled : bool;
  name : string option;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album : Album.t;
}

val print : Format.formatter -> t -> unit

module Schema : Table_intf.Schema

val list :
  (module Caqti_lwt.CONNECTION) ->
  unit ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val insert :
  (module Caqti_lwt.CONNECTION) ->
  key:Uuidm.t ->
  name:string option ->
  album:Album.t ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val of_key :
  (module Caqti_lwt.CONNECTION) ->
  share_key:Uuidm.t ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val of_key' :
  (module Caqti_lwt.CONNECTION) ->
  share_key:Uuidm.t ->
  (t, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val with_album :
  Album.t ->
  (module Caqti_lwt.CONNECTION) ->
  (t list, [> Caqti_error.call_or_retrieve ]) result Lwt.t
