open! Brr
open Brr_io
open Fut.Result_syntax
open Utils

let csrf_token_header =
  j "X-CSRF-Token" (* TODO this should be shared with the server*)

let get_token () =
  let open Fetch in
  let* response = url (Jstr.v "/api/token") in
  match Response.headers response |> Headers.find csrf_token_header with
  | None -> Fut.error (Jv.Error.v (Jstr.v "Failed to get token."))
  | Some token -> Fut.ok token

let put_reaction ~item_uuid album_or_share emoji =
  let base =
    match album_or_share with
    | Shared.Types.Share share_uuid -> Printf.sprintf "share/%s" share_uuid
    | Album album_uuid -> Printf.sprintf "album/%s" album_uuid
  in
  let url = Printf.sprintf "/api/%s/item/%s/reaction" base item_uuid in
  let* token = get_token () in
  let init =
    let headers = Fetch.Headers.of_assoc [(csrf_token_header, token)] in
    let body = Fetch.Body.of_jstr (j emoji) in
    Fetch.Request.init ~headers ~method':(j "PUT") ~body ()
  in
  Fetch.url ~init (j url)

let put_album ~album_uuid ?featured_item () =
  let open Shared.Endpoints.Album.Update in
  let url = route album_uuid in
  let params = { featured_item } in
  let body = Jsont_brr.encode params_jsont params |> Result.get_exn in
  let* token = get_token () in
  let init =
    let headers = Fetch.Headers.of_assoc [(csrf_token_header, token)] in
    let body = Fetch.Body.of_jstr body in
    Fetch.Request.init ~headers ~method':(j "PUT") ~body ()
  in
  Fetch.url ~init (j url)
