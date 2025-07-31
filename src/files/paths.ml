(*

  File handling is a bit tricky because Photocaml targets two kinds of users:

  - Users who want a way to manage and share their "local" photo library. Photos
    should be "naturally" organized on the server filesystem in a simple
    hierarchy. These are called "local" users and files.

  - Users of Photocaml as a SaaS. These users never interact physically with the
    server. Their files don't need to be organized in a meaningful hierarchy and
    we store them according to their UUID in a git objects fashion.

  Local photos folders: 

  Root: <library>/ User: <library>/<username>/ Album:
  <library>/<username>/<album_name>/ (should support nested albums) Item:
  <library>/<username>/<album_name>/<original_item_name>


  Managed photos folders:

  Root:   <data>/ Users:  <data>/users/ User:   <data>/users/FA/3C/<uuid>/ Item:
  <data>/users/FA/3C/<user-uuid>/FA/3C/<item-uuid>/

  Note that only the original files are organized in an album hierarchy when
  manipulating "local" items. Resized images and tiles are still stored in the
  <data> folders.

  - "Originals" or "Sources" are kept untouched in the <library> folder when
    "local" and re-encoded in the <data> folder otherwise.

  - "Full" size versions, served before zooming on the tiles are generated when
    an original is uploaded and stores in the <data> folder. 

  - "Thumbs" and "Tiles" are generated on the fly and kept in the <cache>
    folder.

  An item I is "local" if its [primary_album] is local and has the same (local)
  owner as I.

  !!!!
  It is important to update the location of physical files when the "locality"
  of an album changes.
  !!!!
*)

let log = Config.sub_log "photocaml.files.paths"

module Image = Model.Image

module Managed = struct
  let root ~(config : Config.t) = config.data_folder
  let users ~config = Fpath.(root ~config / "users")

  let user ~config (user : Model.Account.t) =
    let uuid_path = Uuid_store.dir_of_uuid user.uuid in
    Fpath.(users ~config // uuid_path)

  let item ~config (item : Image.t) ?(owner = item.owner) () =
    let uuid_path = Uuid_store.dir_of_uuid item.uuid in
    Fpath.(user ~config owner // uuid_path)

  let item_in_cache ~(config : Config.t) (item : Image.t) =
    let uuid_path = Uuid_store.dir_of_uuid item.uuid in
    Fpath.(config.cache_folder // uuid_path)
end

module Local = struct
  let root ~(config : Config.t) = config.library_folder

  let user ~config (user : Model.Account.t) =
    Fpath.(root ~config / user.username)

  let item ~(config : Config.t) (item : Image.t) =
    (* TODO beurk *)
    let album =
      Option.get_exn_or "Local item must have a primary album"
        item.primary_album
    in
    (* TODO handle nested albums *)
    Fpath.(user ~config item.owner / album.name)
end

module Variant = struct
  type t = Source | Thumbnail | Full | Tiles

  let of_string = function
    | "thumb" -> Some Thumbnail
    | "full" -> Some Full
    | "tiles" -> Some Tiles
    | "original" -> Some Source
    | _ -> None

  let to_string = function
    | Thumbnail -> "thumb"
    | Full -> "full"
    | Tiles -> "tiles"
    | Source -> "original"

  let jpeg t = Format.sprintf "%s.jpeg" (to_string t)
end

type kind = Managed_directory of Fpath.t | Source_file of Fpath.t

let source_when_ready ~config (image : Image.t) =
  let open Lwt.Syntax in
  match image.source.path_in_library with
  | None ->
      let+ () =
        match
          Hashtbl.find_opt Process_queue.current (Initial_processing image.id)
        with
        | None -> Lwt.return_unit
        | Some waiter ->
            log.debug (fun log ->
                log "Waiting for the initial processing to finish.");
            waiter
      in
      Managed_directory (Managed.item ~config image ())
  | Some path_in_library ->
      let local_path = Fpath.(config.library_folder // path_in_library) in
      Lwt.return (Source_file local_path)

(* [path_of_variant ~source variant] returns the complete path to a file:
   - [Source] are in the source folder. [Managed] source files names are
     standardized, [Manual] source files names are the original ones.
   - [Full] are in a managed data/users folder
   - [Thumbnail] and [Tiles] are *)
let path_of_variant ~config ~source (item : Image.t) (variant : Variant.t) =
  (* TODO This matching shows that the "kind" abstrzaction is not the good one
     *)
  match (source, variant) with
  | Source_file src, Source -> src
  | Source_file _, Full ->
      let user_dir = Managed.item ~config item () in
      Fpath.(user_dir / Variant.jpeg Full)
  | Managed_directory user_dir, ((Source | Full) as variant) ->
      Fpath.(user_dir / Variant.jpeg variant)
  | _, Thumbnail ->
      let cache_dir = Managed.item_in_cache ~config item in
      Fpath.(cache_dir / Variant.jpeg Thumbnail)
  | _, Tiles -> Fpath.(Managed.item_in_cache ~config item / "tiles")

let path_of_item ~config item variant =
  let open Lwt.Syntax in
  let+ source = source_when_ready ~config item in
  path_of_variant ~config ~source item variant
