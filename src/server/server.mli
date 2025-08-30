(** The server is organized in the following way:
    - The [Server] module contains the entry point and router
    - The other toplevel modules contain handlers (todo: move them to a
      sub-library ?)
    - The [Message] library contains description of json messages used to
      communicate with the client.
    - The [Api] library modules handle fetching objects from the database and
      sending json responses as described in [Message].
    - The [View] library modules use the [Api] to fetch objects but return html
      as an answer, not json.
    - The [Session] library abstract session handling and use Dream's [session]
      under the hood. *)

val main :
  Config.t ->
  string option ->
  int option ->
  bool ->
  string option ->
  bool ->
  unit ->
  unit
(** Start the server *)
