include Types.User
open Rights

type _ authorized =
  | User : t -> t authorized
  | Registered_user : Account.t -> Account.t authorized

let is_anonymous t = match t with Anonymous _ -> true | Registered _ -> false

let check_policy (type b) user (action : b action) : b authorized option =
  let is_registred =
    match user with Anonymous _ -> None | Registered account -> Some account
  in
  match action with
  | Albums _ ->
      (* Todo: finer control *)
      Option.map (fun account -> Registered_user account) is_registred
  | Album (album, _) ->
      Option.bind is_registred (fun account ->
          match album.owner with
          (* todo: abstract type for id ?  *)
          | Some id when Int.equal id account.id ->
              Some (Registered_user account)
          | _ -> None)

let can user action = Option.is_some (check_policy user action)
let can_create_albums user = can user (Albums `Edit)
