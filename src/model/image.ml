open Schemas.Image
include Types.Image

let log = Config.sub_log "photocaml.model.image"

let size t =
  match t.metadata.angle with
  | D0 | D180 -> (t.metadata.width, t.metadata.height)
  | D90 | D270 -> (t.metadata.height, t.metadata.width)

let path_to_file ~(config : Config.t) t =
  Fpath.append config.library_folder t.path_in_library

let make_source ~(config : Config.t) ~path (stats : Unix.stats) =
  let name = Fpath.(rem_ext path |> basename) in
  let path_in_library = Config.path_in_library ~config path in
  {
    name;
    path;
    path_in_library;
    st_size = stats.st_size;
    st_mtime = stats.st_mtime;
    st_ctime = stats.st_ctime;
  }

let add_image_to_album db image item_id =
  log.debug (fun log ->
      log "Image.path_in_data = %S"
      @@ Fpath.to_string image.source.path_in_library);
  let album_path_in_library = Fpath.parent image.source.path_in_library in
  log.debug (fun log ->
      log "Image.path_in_data = %a\nAlbum.path_inlibrary = %a" Fpath.pp
        image.source.path_in_library Fpath.pp album_path_in_library);
  let open Lwt_result.Syntax in
  let* album = Schemas.Album.find_by_path db album_path_in_library in
  match album with
  | Some album ->
      log.debug (fun log -> log "Found album");
      Schemas.Images_of_album.(
        insert db { album_id = album.Types.Album.id; item_id })
      |> Lwt_result.map ignore
  | None ->
      log.debug (fun log ->
          log "Not found album %S" @@ Fpath.to_string album_path_in_library);
      Lwt_result.return ()

let make (config : Config.t) db ~get_metadata source =
  let open Lwt.Syntax in
  let* img = find_by_path db ~path:source.path_in_library in
  match img with
  | Ok (Some t) ->
      log.debug (fun log -> log "Image already in db\n");
      Lwt.return t
  | Ok None ->
      log.debug (fun log -> log "Image not yet in db\n");
      let* metadata = get_metadata source.path in
      let deterministic = Option.is_some config.seed in
      let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
      let img = { id = None; owner = None; uuid; source; metadata } in
      let%lwt res =
        let open Lwt_result.Syntax in
        let* id = insert db img in
        add_image_to_album db img id
      in
      res
      |> Result.iter_err (fun err ->
             log.debug (fun log -> log "Error: %a" Caqti_error.pp err);
             raise @@ Caqti_error.Exn err);
      Lwt.return img
  | Error err -> raise @@ Caqti_error.Exn err

let dummy_path = Fpath.v "/dummy"

(** Used for images uploaded via the web interface which have not yet been
    processed *)
let create_placeholder ~uuid ~original_name ?album ~(user : Account.t) db =
  let source =
    {
      name = original_name;
      path = dummy_path;
      path_in_library = dummy_path;
      st_size = 0;
      st_mtime = 0.;
      st_ctime = 0.;
    }
  in
  let metadata =
    (* TODO we could at least check the dimension and angle of the image *)
    Metadata.{ width = 0; height = 0; angle = D0; exif = String.Map.empty }
  in
  let img = { id = None; owner = Some user; uuid; source; metadata } in
  let open Lwt_result.Syntax in
  let (module Db : Caqti_lwt.CONNECTION) = db in
  Db.with_transaction @@ fun () ->
  let* res =
    let open Lwt_result.Syntax in
    let+ id = insert db img in
    { img with id = Some id }
  in
  let+ i =
    let item_id = Option.get_exn_or "Inserted image must have an id" res.id in
    match album with
    | None -> Lwt_result.return (-1)
    | Some { Types.Album.id; _ } ->
        log.info (fun l -> l "Inserting items_of_album %i %i" id item_id);
        Schemas.Images_of_album.(insert db { album_id = id; item_id })
  in
  log.info (fun l -> l "New row: %i" i);

  res

let is_image_of_share = is_image_of_share
let images_of_share = images_of_share
let images_of_album = images_of_album
let find_by_key = find_by_key
