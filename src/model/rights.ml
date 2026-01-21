module Log = (val Config.sub_log "photocaml.model.rights")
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
  | Album :
      Album.t * [ common | `Add_images of Image.t list ]
      -> Account.t action
  | Share : Uuidm.t * String.Set.t * [ `Read | `Comment ] -> User.t action
  | Image : Image.t * common -> User.t action
  | Comment : Comment.t * common -> User.t action
  | Device_upload : unit -> Account.t action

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

let check_policy (type b) request user (action : b action) :
    (b authorized option, _) Lwt_result.t =
  match (action, user) with
  | (Albums _ | Album _), User.Anonymous _ -> Lwt_result.return None
  | Albums _, User.Registered account ->
      (* Todo: finer control *)
      Lwt_result.return (Some (Registered_user account))
  | Album (album, #common), Registered account ->
      Lwt_result.return
      @@
      (* todo: abstract type for id ?  *)
      if Int.equal album.owner account.id then Some (Registered_user account)
      else None
  | Album (album, `Add_images images), Registered account ->
      Lwt_result.return
      @@
      (* todo: abstract type for id ?  *)
      if
        Int.equal album.owner account.id
        && not
             (List.exists
                ~f:(fun { Image.owner; _ } -> owner.id <> account.id)
                images)
      then Some (Registered_user account)
      else None
  | Share (share_key, shares, (`Read | `Comment)), id ->
      let share_is_allowed =
        String.Set.mem (Uuidm.to_string share_key) shares
      in
      if not share_is_allowed then Lwt_result.return None
      else Lwt_result.return (Some (User { id }))
  | Image (image, (`Read | `Comment)), (Registered account as id) ->
      (* To read an image a registered user must own it, or have access to a
         share containing that image. TODO *)
      if Int.equal image.owner.id account.id then
        Lwt_result.return (Some (User { id }))
      else Lwt_result.return None
  | Image (image, (`Read | `Comment)), (Anonymous anon as id) ->
      (* To read an image an anonymous user must know a share containing that
         image. *)
      let item_id = image.id in
      Lwt_list.exists_p
        (fun share_key ->
          let key =
            Uuidm.of_string share_key
            |> Option.get_exn_or "Session shares are valid uuids."
          in
          Log.debug (fun log -> log "Share key is %S" share_key);
          match%lwt Dream.sql request (Share.of_key ~share_key:key) with
          | Ok (Some share) -> (
              Log.debug (fun log ->
                  log "Looking for item %i in share %S (Album = %S) " item_id
                    share_key share.album.name);
              match%lwt
                Dream.sql request
                  (Image.is_image_of_share ~image_id:image.id share)
              with
              | Ok true -> Lwt.return true
              | _ -> Lwt.return false)
          | _ -> Lwt.return false)
        (String.Set.to_list anon.shares)
      |> Lwt.map (function false -> Ok None | true -> Ok (Some (User { id })))
  | Image _, _ -> Lwt_result.return None
  | Comment (comment, `Edit), user ->
      let authorized =
        match (user, comment.author) with
        | Anonymous { id; _ }, Anonymous { id = id'; _ }
          when String.equal id id' ->
            true
        | Registered { id; _ }, Registered { id = id'; _ } when id = id' -> true
        | _ -> false
      in
      if authorized then Lwt_result.return (Some (User { id = user }))
      else Lwt_result.return None
  | Comment _, _ -> Lwt_result.return None
  | Device_upload (), user -> (
      Lwt_result.return
      @@
      match user with
      | Anonymous _ -> None
      | Registered account -> Some (Registered_user account))

let check_policy_opt request user action =
  check_policy request user action |> Lwt.map (Result.get_or ~default:None)

let can request user action =
  let open Lwt.Syntax in
  let+ check = check_policy_opt request user action in
  Option.is_some check

let can_create_albums request user = can request user (Albums `Edit)
