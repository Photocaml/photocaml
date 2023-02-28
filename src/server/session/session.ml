type t = Dream.request

module Field = struct
  let share = "share_key"
  let username = "share_username"
end

let of_request request : t = request
let update_share t ~share_key = Dream.set_session_field t Field.share share_key
let get_share t = Dream.session_field t Field.share

(* Only useful for anonymous users *)
let update_username t ~username =
  Dream.set_session_field t Field.username username

let get_username t = Dream.session_field t Field.username
