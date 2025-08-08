open Lwt.Syntax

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

let get_user t =
  let open Lwt_result.Syntax in
  match Dream.session_field t Field.account_id with
  | None ->
      Lwt_result.return
      @@ Model.User.Anonymous
           {
             id = Dream.session_id t;
             username = Option.value ~default:"" (get_username t);
             (* TODO default username ?*)
             shares = get_shares t;
           }
  | Some id ->
      let id : int = Marshal.from_string id 0 in
      let+ account = Dream.sql t (Model.Account.find_by_id ~id) in
      Model.User.Registered account

let renew_session_after_login request { Model.Account.id; _ } =
  (* TODO: transfer shares ? *)
  let* () = Dream.invalidate_session request in
  let id = Marshal.to_string id [] in
  Dream.set_session_field request Field.account_id id

let user_is_signed_in t =
  match Dream.session_field t Field.account_id with
  | None -> false
  | Some _ -> true

let with_user ~fallback request f =
  let session = of_request request in
  match%lwt get_user session with
  | Ok user -> f user
  | Error _ -> fallback request

let handle_with_user ~fallback request f = with_user ~fallback request f

let handle_with_user_or_unauthorized request f =
  let fallback = fun _ -> Dream.empty `Unauthorized in
  with_user ~fallback request f

let handle_with_user_if_authorized ~else_ request action f =
  let f user =
    let* check = Model.Rights.check_policy request user action in
    match check with
    | Error _ | Ok None -> else_ request
    | Ok (Some auth_infos) -> f auth_infos
  in
  with_user ~fallback:else_ request f

let handle_with_authorized_user_exn request action f =
  handle_with_user_if_authorized
    ~else_:(fun _ -> Dream.empty `Unauthorized)
    request action f
