include Types.Comment
open Schemas.Comment

let log = Config.sub_log "model"

module Publication = Hermes.Make_publication (struct
  module Key = Int

  type nonrec t = t Messages.Update.t

  let name = "comments"
  let load_initial_values () = []
end)

let to_message (user : Types.User.id) { uuid; item; author; content; _ } =
  let uuid = Uuidm.to_string uuid in
  let kind, reaction, text =
    match content with
    | Reaction reaction -> (Messages.Comment.Reaction, reaction, "")
    | Text { reaction; text } -> (Text, Option.get_or ~default:"" reaction, text)
  in
  let item_uuid =
    Option.map (fun { Image.uuid; _ } -> Uuidm.to_string uuid) item
  in
  match author with
  | Anonymous { id = author_id; username; _ } ->
      let editor =
        match user with
        | Anonymous { id; _ } when String.equal author_id id -> true
        | _ -> false
      in
      {
        Messages.Comment.uuid;
        item_uuid;
        kind;
        reaction;
        text;
        username;
        editor;
      }
  | Registered { id = author_id; username; _ } ->
      let editor =
        match user with
        | Registered { id; _ } when Int.equal author_id id -> true
        | _ -> false
      in
      {
        Messages.Comment.uuid;
        item_uuid;
        kind;
        reaction;
        text;
        username;
        editor;
      }

let insert (item : Image.t) ?parent_id uuid (album : Album.t) share ~reaction
    ~body author db =
  let post_time = Unix.gettimeofday () in
  let author =
    match author with
    | User.Anonymous { id; username; _ } -> (true, Some id, Some username, None)
    | Registered { id; _ } -> (false, None, None, Some id)
  in
  let album_id = album.id in
  let share_id = Option.bind share (fun (s : Share.t) -> s.id) in
  insert db ~item_id:(Some item.id) ~parent_id ~uuid ~album_id ~share_id
    ~post_time ~author ~reaction ~body

let delete = delete
let for_album (album : Album.t) = for_album ~album_id:album.id

let for_share (share : Share.t) =
  for_share
    ~share_id:(Option.get_exn_or "share from db must have an id" share.id)

let count_for_item (item : Image.t) = function
  | Shared.Types.Album album ->
      total_count_for_item ~item_id:item.id ~album_id:album.Album.id
  | Share share ->
      count_for_item ~item_id:item.id
        ~share_id:
          (Option.get_exn_or "share from db must have an id" share.Share.id)

let by_id = by_id
let by_uuid = by_uuid
