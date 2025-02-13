type t = Dream.request

module Field = struct
  let share = "share_key"
  let username = "anon_username"
  let account_id = "account_id"
end

type shares = String.Set.t

let of_request request : t = request

let get_shares t : shares =
  match Dream.session_field t Field.share with
  | None -> String.Set.empty
  | Some bytes -> Marshal.from_string bytes 0

let add_share t ~share_key =
  let shares = get_shares t in
  let shares = String.Set.add share_key shares in
  Dream.set_session_field t Field.share (Marshal.to_string shares [])

(* Only useful for anonymous users *)
let update_username t ~username =
  Dream.set_session_field t Field.username username

let get_username t = Dream.session_field t Field.username

let renew_session_after_login request { Model.Account.id; _ } =
  (* TODO: transfer shares ? *)
  let open Lwt.Syntax in
  let* () = Dream.invalidate_session request in
  let id = Marshal.to_string id [] in
  Dream.set_session_field request Field.account_id id

let user_is_signed_in t =
  match Dream.session_field t Field.account_id with
  | None -> false
  | Some _ -> true
