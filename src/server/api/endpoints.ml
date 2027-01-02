(* TODO one more module for this ? This is going all over the place... *)

type method_ = Dream.method_

module type S = sig
  val method_ : method_

  type params

  val params_jsont : params Jsont.t
  val route : string

  val handler : Config.t -> Dream.request -> params -> Dream.response Lwt.t
  (** TODO put security checks at that level. With ghost types describing the
      required rights ? *)
end

module Album = struct
  let uuid_param = ":album_uuid"

  module Update = struct
    include Shared.Endpoints.Album.Update

    let route = route uuid_param
    let handler = Album.update
  end

  let update = (module Update : S)
end

module Log = (val Config.sub_log "photocaml.api.endpoints")

let handle config (module Endpoint : S) =
  let open Lwt.Syntax in
  let handler request =
    Common.with_valid_csrf_header' request @@ fun () ->
    let* body = Dream.body request in
    match Jsont_bytesrw.decode_string Endpoint.params_jsont body with
    | Error msg ->
        Log.warn (fun l -> l "%s" msg);
        Dream.empty `Bad_Request
    | Ok params -> Endpoint.handler config request params
  in
  match Endpoint.method_ with
  | `PUT -> Dream.put Endpoint.route handler
  | _ -> failwith "not implemented"
