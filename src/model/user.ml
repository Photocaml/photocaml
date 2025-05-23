include Types.User
open Rights

type 'a right = 'a Rights.item * Rights.t

let is_anonymous t = match t with Anonymous _ -> true | Registered _ -> false

let can user : 'a right -> bool =
  let is_registred =
    match user with Anonymous _ -> false | Registered _ -> true
  in
  function
  | Albums, `Edit ->
      (* Todo: finer control *)
      is_registred
  | Albums, (`Upload | `Comment | `Read) -> false

let can_create_albums user = can user (Albums, `Edit)
