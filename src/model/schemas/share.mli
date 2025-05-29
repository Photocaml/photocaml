open Types

type t = {
  id : int option;
  key : string;
  enabled : bool;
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
  key:string ->
  album:Album.t ->
  (unit, [> Caqti_error.call_or_retrieve ]) result Lwt.t

val of_key :
  (module Caqti_lwt.CONNECTION) ->
  share_key:string ->
  (t option, [> Caqti_error.call_or_retrieve ]) result Lwt.t
