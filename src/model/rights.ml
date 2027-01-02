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

let check_policy (type b) context user (action : b action) :
    (b authorized option, _) result =
  match (action, user) with
  | (Albums _ | Album _), User.Anonymous _ -> Ok None
  | Albums _, User.Registered account ->
      (* Todo: finer control *)
      Ok (Some (Registered_user account))
  | Album (album, #common), Registered account ->
      Ok
        (if
           (* todo: abstract type for id ?  *)
           Int.equal album.owner account.id
         then Some (Registered_user account)
         else None)
  | Album (album, `Add_images images), Registered account ->
      Ok
        (if
           (* todo: abstract type for id ?  *)
           Int.equal album.owner account.id
           && not
                (List.exists
                   ~f:(fun { Image.owner; _ } -> owner.id <> account.id)
                   images)
         then Some (Registered_user account)
         else None)
  | Share (share_key, shares, (`Read | `Comment)), id ->
      let share_is_allowed =
        String.Set.mem (Uuidm.to_string share_key) shares
      in
      if not share_is_allowed then Ok None else Ok (Some (User { id }))
  | Image (image, (`Read | `Comment)), (Registered account as id) ->
      (* To read an image a registered user must own it, or have access to a
         share containing that image. TODO *)
      if Int.equal image.owner.id account.id then Ok (Some (User { id }))
      else Ok None
  | Image (image, (`Read | `Comment)), (Anonymous anon as id) -> (
      (* To read an image an anonymous user must know a share containing that
         image. *)
      let item_id = image.id in
      List.exists (* todo could make async or // *)
        ~f:(fun share_key ->
          let key =
            Uuidm.of_string share_key
            |> Option.get_exn_or "Session shares are valid uuids."
          in
          Log.debug (fun log -> log "Share key is %S" share_key);
          match Context.sql context (Share.of_key ~share_key:key) with
          | Ok (Some share) -> (
              Log.debug (fun log ->
                  log "Looking for item %i in share %S (Album = %S) " item_id
                    share_key share.album.name);
              match
                Context.sql context
                  (Image.is_image_of_share ~image_id:image.id share)
              with
              | Ok true -> true
              | _ -> false)
          | _ -> false)
        (String.Set.to_list anon.shares)
      |> function
      | false -> Ok None
      | true -> Ok (Some (User { id })))
  | Image _, _ -> Ok None
  | Comment (comment, `Edit), user ->
      let authorized =
        match (user, comment.author) with
        | Anonymous { id; _ }, Anonymous { id = id'; _ }
          when String.equal id id' ->
            true
        | Registered { id; _ }, Registered { id = id'; _ } when id = id' -> true
        | _ -> false
      in
      if authorized then Ok (Some (User { id = user })) else Ok None
  | Comment _, _ -> Ok None
  | Device_upload (), user ->
      Ok
        (match user with
        | Anonymous _ -> None
        | Registered account -> Some (Registered_user account))

let check_policy_opt context user action =
  check_policy context user action |> Result.get_or ~default:None

let can context user action =
  let check = check_policy_opt context user action in
  Option.is_some check

let can_create_albums context user = can context user (Albums `Edit)
