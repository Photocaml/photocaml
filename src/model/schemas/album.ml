let log = Config.sub_log "photocaml.model.album"

type t = {
  id : int;
  owner : int option;
  name : string;
  description : string;
  source_path : Fpath.t option;
  path_in_library : Fpath.t option;
}

module Schema = struct
  let table =
    {| CREATE TABLE albums (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255)) |}

  let table_v2 =
    {| CREATE TABLE albums_v2 (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      owner_id INTEGER,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255),
      FOREIGN KEY(owner_id) REFERENCES accounts(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let copy = {| INSERT INTO albums SELECT * FROM albums_v2 |}

  let to_v2 =
    Migration_utils.alter_table ~table_name:"albums" ~new_name:"albums"
      ~temp_table_name:"albums_v2" ~temp_table:table_v2 ~copy ()

  let add_foreign_key_indexes =
    [ {| CREATE INDEX albums_owner_id_index
            ON albums(owner_id) |} ]

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 2 Migration.Builder.(empty >>* to_v2 >>* add_foreign_key_indexes))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode { id; owner; name; description; source_path; path_in_library } =
      Ok (id, owner, name, description, source_path, path_in_library)
    in
    let decode (id, owner, name, description, source_path, path_in_library) =
      Ok { id; owner; name; description; source_path; path_in_library }
    in
    let rep = t6 int (option int) string string (option fpath) (option fpath) in
    custom ~encode ~decode rep

  let insert =
    (t5 (option int) string string (option fpath) (option fpath) ->! int)
    @@ "INSERT INTO albums (owner_id, name, description, source_path, \
        path_in_library) VALUES (?,?,?,?,?) RETURNING id"

  let select_by_path =
    (fpath ->? caqti_type) @@ "SELECT * FROM albums WHERE path_in_library IS ?"
end

let t = Query.caqti_type

let insert (module Db : Caqti_lwt.CONNECTION) ~owner ~name ~description ~path
    ~path_in_library =
  let open Lwt_result.Syntax in
  let+ id =
    Db.find Query.insert (owner, name, description, path, path_in_library)
  in
  { id; owner; name; description; source_path = path; path_in_library }

let find_by_path (module Db : Caqti_lwt.CONNECTION) path =
  Db.find_opt Query.select_by_path path
