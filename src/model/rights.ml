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
  match (action, user) with
  | Albums _, User.Registered account ->
      (* Todo: finer control *)
      Lwt_result.return (Some (Registered_user account))
  | Album (album, _), Registered account -> (
      Lwt_result.return
      @@
      match album.owner with
      (* todo: abstract type for id ?  *)
      | Some id when Int.equal id account.id -> Some (Registered_user account)
      | _ -> None)
  | Image (image, (`Read | `Comment)), (Registered account as id) ->
      (* To read an image a registered user must own it, or have access to a
         share containing that image. *)
      if Int.equal image.owner.id account.id then
        Lwt_result.return (Some (User { id }))
      else Lwt_result.return None
  | _ -> Lwt_result.return None

let check_policy_opt request user action =
  check_policy request user action |> Lwt.map (Result.get_or ~default:None)

let can request user action =
  let open Lwt.Syntax in
  let+ check = check_policy_opt request user action in
  Option.is_some check

let can_create_albums request user = can request user (Albums `Edit)
