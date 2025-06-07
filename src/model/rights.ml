(** Content have different granularity:
    - an [item] is a single photo or video of note
    - an [album] is a collection of items

    There is multiple way to gain permissions:
    - a [share] can gives access to one (or multiple) albums
    - a [user] might have access to albums and items

    Permissions will be attached to:
    - Shares: when a user is identificated through a sharing link, all items and
      albums in the share will have the same permissions.
    - Couples user/items, user/albums

    Basic permission: Read: for album and item Write: for album and item Upload
    for album Admin: for album Comment: for album

    There is also a notion of ownership: owner of an item / album / share always
    have admin right on them.

    Users can also be admin, that' a special role that allow one to modify other
    users. *)

type common = [ `Read | `Edit | `Comment ]
type collection = [ common | `Edit | `Upload ]
type t = [ common | collection ]
type _ item = Albums
type 'a with_rights = 'a item * t list

let order = [ `Edit; `Upload; `Comment; `Read ]

type _ action =
  | Albums : [ `Read | `Edit ] -> Account.t action
  | Album : Album.t * common -> Account.t action
  | Image : Image.t * common -> User.t action

type _ authorized =
  | User : User.t -> User.t authorized
  | Registered_user : Account.t -> Account.t authorized

let compare (r : t) (r' : t) =
  let res_opt =
    let open Option in
    let+ i, _ = List.find_idx ~f:(Equal.physical r) order in
    let+ i', _ = List.find_idx ~f:(Equal.physical r') order in
    Int.compare i i'
  in
  Option.get_lazy (fun () -> assert false) res_opt

let check_policy (type b) _request user (action : b action) :
    (b authorized option, _) Lwt_result.t =
  let is_registred =
    match user with
    | User.Anonymous _ -> None
    | Registered account -> Some account
  in
  match action with
  | Albums _ ->
      (* Todo: finer control *)
      Option.map (fun account -> Registered_user account) is_registred
      |> Lwt_result.return
  | Album (album, _) ->
      Option.bind is_registred (fun account ->
          match album.owner with
          (* todo: abstract type for id ?  *)
          | Some id when Int.equal id account.id ->
              Some (Registered_user account)
          | _ -> None)
      |> Lwt_result.return
  | Image _ -> assert false

let check_policy_opt request user action =
  check_policy request user action |> Lwt.map (Result.get_or ~default:None)

let can request user action =
  let open Lwt.Syntax in
  let+ check = check_policy_opt request user action in
  Option.is_some check

let can_create_albums request user = can request user (Albums `Edit)
