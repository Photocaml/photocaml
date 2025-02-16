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
    (fpath ->? caqti_type) @@ "SELECT * FROM albums WHERE path_in_library IS ?"
end

let t = Query.caqti_type

let insert (module Db : Caqti_lwt.CONNECTION) ~name ~description ~path
    ~path_in_library =
  let open Lwt_result.Syntax in
  let+ id = Db.find Query.insert (name, description, path, path_in_library) in
  { id; name; description; source_path = path; path_in_library }

let find_by_path (module Db : Caqti_lwt.CONNECTION) path =
  Db.find_opt Query.select_by_path path
