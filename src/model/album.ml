let log = Dream.sub_log "photocaml.model.album"

type t = {
  id : int;
  name : string;
  description : string;
  source_path : Fpath.t;
  path_in_library : Fpath.t;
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
    let rep = tup4 int string string (tup2 fpath fpath) in
    custom ~encode ~decode rep

  let insert =
    (tup4 string string fpath fpath ->! int)
    @@ "INSERT INTO albums (name, description, source_path, path_in_library) \
        VALUES (?,?,?,?) RETURNING id"

  let select_by_path =
    Caqti_type.(fpath ->? caqti_type)
    @@ "SELECT * FROM albums WHERE path_in_library IS ?"
end

let insert (module Db : Caqti_lwt.CONNECTION) ~name ~description ~path
    ~path_in_library =
  Db.find Query.insert (name, description, path, path_in_library)

let make ~(config : Config.t) pool ?(id = 0) ?(description = "") path =
  let open Lwt.Syntax in
  let path_in_library = Config.path_in_library ~config path in
  let* album =
    Caqti_lwt.Pool.use
      (fun (module Db : Caqti_lwt.CONNECTION) ->
        Db.find_opt Query.select_by_path path_in_library)
      pool
  in
  match album with
  | Ok (Some t) ->
      log.info (fun log -> log "Album already %a in Db" Fpath.pp path);
      Lwt_result.return ()
  | Ok None ->
      log.info (fun log ->
          log "Creating album %a\nIn library: %a" Fpath.pp path Fpath.pp
            path_in_library);
      let name = Fpath.basename path in
      Caqti_lwt.Pool.use
        (fun db ->
          match%lwt insert db ~name ~description ~path ~path_in_library with
          | Ok album_id ->
              let key = Utils.Uuid.new_random_uuid_v4 () in
              log.info (fun log ->
                  log "New share: %S -> %a" key Fpath.pp path_in_library);
              Share.insert db ~key ~album_id
          | Error err -> raise @@ Caqti_error.Exn err)
        pool
  | Error err -> raise @@ Caqti_error.Exn err
