include Types.Comment
open Schemas.Comment

let log = Config.sub_log "model"

let to_message (user : Types.User.id) { text; id; item; author; _ } =
  match author with
  | Anonymous { id = author_id; username; _ } ->
      let editor =
        match user with
        | Anonymous { id; _ } when String.equal author_id id -> true
        | _ -> false
      in
      let item_key = Utils.Uuid.to_string item.uuid in
      { Messages.Comment.id; item_key; text; username; editor }
  | Registered { id = author_id; username; _ } ->
      let editor =
        match user with
        | Registered { id; _ } when Int.equal author_id id -> true
        | _ -> false
      in
      let item_key = Utils.Uuid.to_string item.uuid in
      { Messages.Comment.id; item_key; text; username; editor }

let insert (item : Image.t) ~body author db =
  let post_time = Unix.gettimeofday () in
  let author =
    match author with
    | User.Anonymous { id; username; _ } -> (true, Some id, Some username, None)
    | Registered { id; _ } -> (false, None, None, Some id)
  in
  insert db ~item_id:item.id ~post_time ~author ~body

let delete = delete
let for_item = for_item
let for_share = for_share
let for_album = for_album
let count_for_item = count_for_item
let by_id = by_id
