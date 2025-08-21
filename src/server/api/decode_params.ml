open Model
module Album = Model.Album

let uuid request param ~map =
  match Dream.param request param |> Uuidm.of_string with
  | None -> Lwt_result.fail `Not_a_uid
  | Some value -> map value

let album request () =
  uuid request "album_uuid" ~map:(fun uuid ->
      Dream.sql request (Album.find_by_uuid ~uuid))

let share request () =
  uuid request "share_uuid" ~map:(fun share_key ->
      Dream.sql request (Share.of_key' ~share_key))

let item request () =
  uuid request "item_uuid" ~map:(fun uuid ->
      Dream.sql request (Image.find_by_key' ~uuid))
