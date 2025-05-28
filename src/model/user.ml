include Types.User
open Rights

type _ right = Album_create : Account.t right

type _ authorized =
  | User : t -> t authorized
  | Registered_user : Account.t -> Account.t authorized

let is_anonymous t = match t with Anonymous _ -> true | Registered _ -> false

let can user : _ right -> bool =
  let is_registred =
    match user with Anonymous _ -> false | Registered _ -> true
  in
  function
  | Album_create ->
      (* Todo: finer control *)
      is_registred

let can_v2 (type b) user (right : b right) : b authorized option =
  let is_registred =
    match user with Anonymous _ -> None | Registered account -> Some account
  in
  match right with
  | Album_create ->
      (* Todo: finer control *)
      Option.map (fun account -> Registered_user account) is_registred

let can_create_albums user = can user Album_create
