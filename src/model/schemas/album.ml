open Types.Album

let log = Config.sub_log "photocaml.model.album"

module Schema = struct
  let table =
    {| CREATE TABLE albums (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255)) |}

  let v1_type =
    Caqti_type.Std.(t5 int string string (option fpath) (option fpath))

  let table_v2 =
    {| CREATE TABLE albums_v2 (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      uuid BLOB UNIQUE NOT NULL,
      owner_id INTEGER,
      is_local BOOLEAN DEFAULT false,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255) UNIQUE,
      FOREIGN KEY(owner_id) REFERENCES accounts(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let v2_type_no_id =
    Caqti_type.Std.(
      t7 octets (option int) bool string string (option fpath) (option fpath))

  let v2_type = Caqti_type.Std.(t2 int v2_type_no_id)

  let copy =
    Migration.Process
      (fun config (module Db) ->
        let open Lwt_result.Syntax in
        let select =
          let open Caqti_type.Std in
          let query = Caqti_query.of_string_exn "SELECT * from albums" in
          Caqti_request.create ~oneshot:true unit v1_type
            Caqti_mult.zero_or_more (fun _ -> query)
        in
        let* albums =
          let deterministic = Option.is_some config.seed in
          Db.fold select
            (fun (id, name, description, source_path, path_in_library) acc ->
              let uuid =
                Utils.Uuid.new_random_uuid_v7 ~deterministic ()
                |> Uuidm.to_binary_string
              in
              ( id,
                ( uuid,
                  None,
                  false,
                  name,
                  description,
                  source_path,
                  path_in_library ) )
              :: acc)
            () []
        in
        let insert =
          let open Caqti_type.Std in
          let open Caqti_request.Infix in
          (v2_type ->. unit) @@ "INSERT INTO albums_v2 VALUES (?,?,?,?,?,?,?,?)"
        in
        Lwt_list.fold_left_s
          (fun _ album -> Db.exec insert album)
          (Ok ()) albums)

  let to_v2 =
    Migration_utils.alter_table ~table_name:"albums"
      ~temp_table_name:"albums_v2" ~temp_table:table_v2 ~copy ()

  let add_foreign_key_indexes =
    [
      {| CREATE INDEX albums_owner_id_index
            ON albums(owner_id) |};
      {| CREATE INDEX albums_uuid_index
            ON albums(uuid) |};
    ]

  let migrations =
    Int_map.(
      empty
      |> add 0 Migration.Builder.(empty >> table)
      |> add 2 Migration.Builder.(empty >>? to_v2 >>* add_foreign_key_indexes))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode
        {
          id;
          uuid;
          owner;
          is_local;
          name;
          description;
          source_path;
          path_in_library;
        } =
      Ok
        ( id,
          ( Uuidm.to_binary_string uuid,
            owner,
            is_local,
            name,
            description,
            source_path,
            path_in_library ) )
    in
    let decode
        ( id,
          ( uuid,
            owner,
            is_local,
            name,
            description,
            source_path,
            path_in_library ) ) =
      let uuid =
        Uuidm.of_binary_string uuid
        |> Option.get_exn_or "Invalid UUID in database"
      in
      Ok
        {
          id;
          uuid;
          is_local;
          owner;
          name;
          description;
          source_path;
          path_in_library;
        }
    in
    let rep = Schema.v2_type in
    custom ~encode ~decode rep

  let insert =
    (Schema.v2_type_no_id ->! int)
    @@ "INSERT INTO albums VALUES (NULL,?,?,?,?,?,?,?) RETURNING id"

  let select_by_path =
    (fpath ->? caqti_type) @@ "SELECT * FROM albums WHERE path_in_library IS ?"

  let select_by_uuid =
    (octets ->! caqti_type) @@ "SELECT * FROM albums WHERE uuid IS ?"
end

let t = Query.caqti_type

let insert (module Db : Caqti_lwt.CONNECTION) ~uuid ~owner ~is_local ~name
    ~description ~path ~path_in_library =
  let open Lwt_result.Syntax in
  let+ id =
    let uuid = Uuidm.to_binary_string uuid in
    Db.find Query.insert
      (uuid, owner, is_local, name, description, path, path_in_library)
  in
  {
    id;
    uuid;
    is_local;
    owner;
    name;
    description;
    source_path = path;
    path_in_library;
  }

let find_by_path (module Db : Caqti_lwt.CONNECTION) path =
  Db.find_opt Query.select_by_path path

let find_by_uuid (module Db : Caqti_lwt.CONNECTION) ~uuid =
  Db.find Query.select_by_uuid (Uuidm.to_binary_string uuid)
