include Types.Comment
open Schemas.Comment

let log = Config.sub_log "model"

let to_message ?session_id { text; id; item; author; _ } =
  match author with
  | Anonymous { id = user_id; username } ->
      let editor =
        Option.map_or ~default:false (String.equal user_id) session_id
      in
      let item_key = Uuidm.to_binary_string item.uuid in
      { Messages.Comment.id; item_key; text; username; editor }
  | _ -> failwith "not implemented"

let insert (item : Image.t) ~body author db =
  let post_time = Unix.gettimeofday () in
  let author =
    match author with
    | User.Anonymous { id; username } -> (true, Some id, Some username, None)
    | Registered { id; _ } -> (false, None, None, Some id)
  in
  insert db ~item_id:item.id ~post_time ~author ~body

let delete = delete
let for_item = for_item
let for_share = for_share
let count_for_item = count_for_item
