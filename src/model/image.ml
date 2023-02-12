let log = Dream.sub_log "photocaml.model.image"

type source = {
  name : string;  (** name of the file without the extension *)
  path : string;
  path_in_data : string;
  st_size : int;
  st_mtime : float;
  st_ctime : float;
}

type t = { key : string; source : source; metadata : Metadata.t }
type images = t list

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let table =
    {| CREATE TABLE items (
      key VARCHAR(255) UNIQUE PRIMARY KEY,
      name VARCHAR(255),
      source_path VARCHAR(255),
      path_in_library VARCHAR(255),
      st_size INT,
      st_mtime FLOAT,
      st_ctime FLOAT,
      metadata BLOB) |}

  let caqti_type =
    let encode
        {
          key;
          source = { name; path; path_in_data; st_size; st_mtime; st_ctime };
          metadata;
        } =
      let metadata = Marshal.to_string metadata [] in
      Ok
        ( key,
          name,
          (path, path_in_data, st_size, (st_mtime, st_ctime, metadata)) )
    in
    let decode
        ( key,
          name,
          (path, path_in_data, st_size, (st_mtime, st_ctime, metadata)) ) =
      let metadata = Marshal.from_string metadata 0 in
      Ok
        {
          key;
          source = { name; path; path_in_data; st_size; st_mtime; st_ctime };
          metadata;
        }
    in
    let rep =
      tup3 string string (tup4 string string int (tup3 float float octets))
    in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->. unit) @@ "INSERT INTO items VALUES (?,?,?,?,?,?,?,?)"

  let select_by_path =
    (string ->? caqti_type) @@ "SELECT * FROM items WHERE path_in_library IS ?"

  let select_by_key =
    (string ->! caqti_type) @@ "SELECT * FROM items WHERE key IS ?"

  let select_all = (unit ->* caqti_type) @@ "SELECT * FROM items"
end

let size t =
  match t.metadata.angle with
  | D0 | D180 -> (t.metadata.width, t.metadata.height)
  | D90 | D270 -> (t.metadata.height, t.metadata.width)

let path_to_file ~(config : Config.t) t =
  Filename.concat config.data_folder t.path_in_data

let make_source ~(config : Config.t) ~path (stats : Unix.stats) =
  let name = Filename.basename path |> Filename.chop_extension in
  (* todo, this is bad, isn't it ? *)
  let path_in_data = String.(drop (length config.data_folder + 1) path) in
  {
    name;
    path;
    path_in_data;
    st_size = stats.st_size;
    st_mtime = stats.st_mtime;
    st_ctime = stats.st_ctime;
  }

let in_db (module DB : Caqti_lwt.CONNECTION) source =
  DB.find_opt Query.select_by_path source.path_in_data

let add_image_to_album (module Db : Caqti_lwt.CONNECTION) image =
  log.debug (fun log -> log "Image.path_in_data = %S" image.source.path_in_data);
  (* todo, use fpath everywhere *)
  let fpath = Fpath.of_string image.source.path_in_data |> Result.get_exn in
  let album_path_in_library =
    Fpath.(parent fpath |> rem_empty_seg |> to_string)
  in
  let open Lwt_result.Syntax in
  let* album = Db.find_opt Album.Query.select_by_path album_path_in_library in
  match album with
  | Some album ->
      log.debug (fun log -> log "Found albuma");
      Images_of_album.(
        Db.exec Query.insert
          { album_id = album.Album.id; image_key = image.key })
  | None ->
      log.debug (fun log -> log "Not found album %S" album_path_in_library);
      Lwt_result.return ()

let make ~config ~get_metadata pool source =
  let open Lwt.Syntax in
  let* img =
    Caqti_lwt.Pool.use
      (fun (module Db : Caqti_lwt.CONNECTION) ->
        Db.find_opt Query.select_by_path source.path_in_data)
      pool
  in
  match img with
  | Ok (Some t) ->
      log.debug (fun log -> log "Image already in db\n");
      Lwt.return t
  | Ok None ->
      log.debug (fun log -> log "Image not yet in db\n");
      let* metadata = get_metadata source.path in
      let key = Utils.Uuid.new_random_uuid_v4 () in
      let img = { key; source; metadata } in
      let%lwt res =
        Caqti_lwt.Pool.use
          (fun (module Db : Caqti_lwt.CONNECTION) ->
            let open Lwt_result.Syntax in
            let* () = Db.exec Query.insert img in
            add_image_to_album (module Db) img)
          pool
      in
      res
      |> Result.iter_err (fun err ->
             log.debug (fun log -> log "Error: %a" Caqti_error.pp err);
             raise @@ Caqti_error.Exn err);
      Lwt.return img
  | Error err -> raise @@ Caqti_error.Exn err
