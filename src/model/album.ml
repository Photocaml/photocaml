let log = Dream.sub_log "photocaml.model.album"

type t = {
  id : int;
  name : string;
  description : string;
  source_path : string;
  path_in_library : string;
}

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let table =
    {| CREATE TABLE albums (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255)) |}

  let caqti_type =
    let encode { id; name; description; source_path; path_in_library } =
      Ok (id, name, description, (source_path, path_in_library))
    in
    let decode (id, name, description, (source_path, path_in_library)) =
      Ok { id; name; description; source_path; path_in_library }
    in
    let rep = tup4 int string string (tup2 string string) in
    custom ~encode ~decode rep

  let insert =
    (tup4 string string string string ->. unit)
    @@ "INSERT INTO albums (name, description, source_path, path_in_library) \
        VALUES (?,?,?,?)"

  let select_by_path =
    (string ->? caqti_type) @@ "SELECT * FROM albums WHERE path_in_library IS ?"
end

let make ~(config : Config.t) pool ?(id = 0) ?(description = "") path =
  (* todo, this is bad, isn't it ? *)
  let path_in_library = String.(drop (length config.data_folder + 1) path) in
  let open Lwt.Syntax in
  let* album =
    Caqti_lwt.Pool.use
      (fun (module Db : Caqti_lwt.CONNECTION) ->
        Db.find_opt Query.select_by_path path_in_library)
      pool
  in
  match album with
  | Ok (Some t) ->
      log.info (fun log -> log "Album already in db: %S" path);
      Lwt.return ()
  | Ok None ->
      log.info (fun log -> log "Album not yet in db: %S" path);
      let name = Filename.basename path in
      let%lwt res =
        Caqti_lwt.Pool.use
          (fun (module Db : Caqti_lwt.CONNECTION) ->
            Db.exec Query.insert (name, description, path, path_in_library))
          pool
      in
      res |> Result.iter_err (fun err -> raise @@ Caqti_error.Exn err);
      Lwt.return ()
  | Error err -> raise @@ Caqti_error.Exn err
