open Model
module Album = Model.Album
open Result.Infix

let uuid s =
  match s |> Uuidm.of_string with
  | None -> Error `Not_a_uid
  | Some value -> Ok value

let album context album_uuid =
  let* uuid = uuid album_uuid in
  Context.sql context (Album.find_by_uuid ~uuid)

let share context share_key =
  let* share_key = uuid share_key in
  Context.sql context (Share.of_key' ~share_key)

let item context item_uuid =
  let* uuid = uuid item_uuid in
  Context.sql context (Image.find_by_key' ~uuid)
