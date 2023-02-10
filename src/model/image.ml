let log = Dream.sub_log "photocaml.image"

type container = Jpg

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
    let open Caqti_type.Std in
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
    let open Caqti_request.Infix in
    let open Caqti_type.Std in
    (caqti_type ->. unit) @@ "INSERT INTO items VALUES (?,?,?,?,?,?,?,?)"

  let select_by_path =
    let open Caqti_request.Infix in
    let open Caqti_type.Std in
    (string ->? caqti_type) @@ "SELECT * FROM items WHERE path_in_library IS ?"

  let select_by_key =
    let open Caqti_request.Infix in
    let open Caqti_type.Std in
    (string ->! caqti_type) @@ "SELECT * FROM items WHERE key IS ?"

  let select_all =
    let open Caqti_request.Infix in
    let open Caqti_type.Std in
    (unit ->* caqti_type) @@ "SELECT * FROM items"
end

let size t =
  match t.metadata.angle with
  | D0 | D180 -> (t.metadata.width, t.metadata.height)
  | D90 | D270 -> (t.metadata.height, t.metadata.width)

let path_to_file ~(config : Config.t) t =
  Filename.concat config.data_folder t.path_in_data

let make_source ~(config : Config.t) ~path (stats : Unix.stats) =
  let name = Filename.basename path |> Filename.chop_extension in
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

let make ~get_metadata pool source =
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
          (fun (module Db : Caqti_lwt.CONNECTION) -> Db.exec Query.insert img)
          pool
      in
      res |> Result.iter_err (fun err -> raise @@ Caqti_error.Exn err);
      Lwt.return img
  | Error err -> raise @@ Caqti_error.Exn err
