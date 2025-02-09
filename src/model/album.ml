let log = Config.sub_log "photocaml.model.album"

type t = {
  id : int;
  name : string;
  description : string;
  source_path : Fpath.t;
  path_in_library : Fpath.t;
}

module Schema = struct
  let table =
    {| CREATE TABLE albums (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255)) |}

  let migrations = Int_map.(empty |> add 0 Migration.Builder.(empty >> table))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode { id; name; description; source_path; path_in_library } =
      Ok (id, name, description, (source_path, path_in_library))
    in
    let decode (id, name, description, (source_path, path_in_library)) =
      Ok { id; name; description; source_path; path_in_library }
    in
    let rep = t4 int string string (t2 fpath fpath) in
    custom ~encode ~decode rep

  let insert =
    (t4 string string fpath fpath ->! int)
    @@ "INSERT INTO albums (name, description, source_path, path_in_library) \
        VALUES (?,?,?,?) RETURNING id"

  let select_by_path =
    Caqti_type.(fpath ->? caqti_type)
    @@ "SELECT * FROM albums WHERE path_in_library IS ?"
end

let insert (module Db : Caqti_lwt.CONNECTION) ~name ~description ~path
    ~path_in_library =
  let open Lwt_result.Syntax in
  let+ id = Db.find Query.insert (name, description, path, path_in_library) in
  { id; name; description; source_path = path; path_in_library }

let make ~(config : Config.t) pool ?(id = 0) ?(description = "") path =
  let open Lwt.Syntax in
  let path_in_library = Config.path_in_library ~config path in
  let* album =
    Caqti_lwt_unix.Pool.use
      (fun (module Db : Caqti_lwt.CONNECTION) ->
        Db.find_opt Query.select_by_path path_in_library)
      pool
  in
  match album with
  | Ok (Some t) ->
      log.info (fun log -> log "Album already %a in Db" Fpath.pp path);
      Lwt_result.return None
  | Ok None ->
      log.info (fun log ->
          log "Creating album %a\nIn library: %a" Fpath.pp path Fpath.pp
            path_in_library);
      let name = Fpath.basename path in
      Caqti_lwt_unix.Pool.use
        (fun db ->
          insert db ~name ~description ~path ~path_in_library
          |> Lwt_result.map Option.some)
        pool
  | Error err -> raise @@ Caqti_error.Exn err
