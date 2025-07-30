(*

  Local photos:
  Root: <library>

  Managed photos:

  Root:   <data>
  Users:  <data>/users
  User:   <data>/users/FA/3C/<uuid>
  Item:  <data>/users/FA/3C/<uuid>/uploads/FA/3C/<uuid>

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
  match Fpath.to_string image.source.path with
  | "/dummy" ->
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
  | _ ->
      let local_path =
        Fpath.(config.library_folder // image.source.path_in_library)
      in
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
