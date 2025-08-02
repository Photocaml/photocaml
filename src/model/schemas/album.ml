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

  (* Only local albums must have a unique name. We use a hack to enforce tht
     constraint by setting `is_local` to `NULL` rather than `false` because
     `NULL` is always unique. *)
  let table_v2 =
    {| CREATE TABLE albums_v2 (
      id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
      uuid BLOB UNIQUE NOT NULL,
      owner_id INTEGER,
      is_local BOOLEAN DEFAULT NULL,
      device_id BLOB DEFAULT NULL,
      name VARCHAR(255),
      description TEXT,
      source_path VARCHAR(255),
      path_in_library VARCHAR(255) UNIQUE,
      UNIQUE(is_local, owner_id, name) ON CONFLICT REPLACE,
      UNIQUE(owner_id, device_id) ON CONFLICT REPLACE,
      FOREIGN KEY(owner_id) REFERENCES accounts(id)
        ON UPDATE CASCADE
        ON DELETE CASCADE) |}

  let v2_type_no_id =
    Caqti_type.Std.(
      t8 octets int (option bool) (option octets) string string (option fpath)
        (option fpath))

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
                  -1,
                  None,
                  None,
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
          (v2_type ->. unit)
          @@ "INSERT INTO albums_v2 VALUES (?,?,?,?,?,?,?,?,?)"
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
          device_id;
          name;
          description;
          source_path;
          path_in_library;
        } =
      let is_local = if is_local then Some true else None in
      Ok
        ( id,
          ( Uuidm.to_binary_string uuid,
            owner,
            is_local,
            Option.map Uuidm.to_binary_string device_id,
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
            device_id,
            name,
            description,
            source_path,
            path_in_library ) ) =
      let uuid =
        Uuidm.of_binary_string uuid
        |> Option.get_exn_or "Invalid UUID in database"
      in
      let device_id =
        Option.map
          (fun device_id ->
            Uuidm.of_binary_string device_id
            |> Option.get_exn_or "Invalid UUID in database")
          device_id
      in
      let is_local = match is_local with Some true -> true | _ -> false in
      Ok
        {
          id;
          uuid;
          is_local;
          device_id;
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
    @@ "INSERT INTO albums VALUES (NULL,?,?,?,?,?,?,?,?) RETURNING id"

  let select_by_device_id_and_owner =
    (t2 octets int ->? caqti_type)
    @@ "SELECT * FROM albums WHERE device_id IS ? AND owner_id IS ?"

  let select_for_device_by_name_and_owner =
    (t2 string int ->* caqti_type)
    @@ "SELECT * FROM albums WHERE device_id IS NOT NULL AND name = ? AND \
        owner_id IS ? ORDER BY id DESC"

  let update_device_id =
    (t2 int octets ->. unit) @@ "UPDATE albums SET device_id = $2 WHERE id = $1"

  let select_by_path =
    (fpath ->? caqti_type) @@ "SELECT * FROM albums WHERE path_in_library IS ?"

  let select_by_uuid =
    (octets ->! caqti_type) @@ "SELECT * FROM albums WHERE uuid IS ?"

  let select_by_owner =
    (int ->* caqti_type) @@ "SELECT * FROM albums WHERE owner_id IS ?"
end

let t = Query.caqti_type

let insert (module Db : Caqti_lwt.CONNECTION) ~uuid ~owner ~is_local ~device_id
    ~name ~description ~path ~path_in_library =
  let open Lwt_result.Syntax in
  let+ id =
    let uuid = Uuidm.to_binary_string uuid in
    let device_id = Option.map Uuidm.to_binary_string device_id in
    let is_local = if is_local then Some true else None in
    Db.find Query.insert
      ( uuid,
        owner,
        is_local,
        device_id,
        name,
        description,
        path,
        path_in_library )
  in
  {
    id;
    uuid;
    is_local;
    device_id;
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

let find_by_device_id_and_owner (module Db : Caqti_lwt.CONNECTION) ~device_id
    (owner : Types.Account.t) =
  Db.find_opt Query.select_by_device_id_and_owner
    (Uuidm.to_binary_string device_id, owner.id)

let find_for_device_by_name_and_owner (module Db : Caqti_lwt.CONNECTION) ~name
    ~owner_id =
  Db.rev_collect_list Query.select_for_device_by_name_and_owner (name, owner_id)

let update_device_id ~album_id ~device_id (module Db : Caqti_lwt.CONNECTION) =
  let device_id = Uuidm.to_binary_string device_id in
  Db.exec Query.update_device_id (album_id, device_id)

let of_user ~owner_id (module Db : Caqti_lwt.CONNECTION) =
  Utils.Error_handling.log_call_or_retrieve_error log
  @@ Db.rev_collect_list Query.select_by_owner owner_id
