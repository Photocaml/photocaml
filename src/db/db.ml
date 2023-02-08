let log = Dream.sub_log "photocaml.database"

open Lwt_result.Syntax
open Lwt.Infix

module Schema = struct
  open Caqti_request.Infix
  open Caqti_type.Std

  let oneshot = false
  let version = 1

  let migrate_queries =
    let mk_query sql = (unit ->. unit) ~oneshot sql in
    [|
      List.map ~f:mk_query
        [
          {| CREATE TABLE migration
              (id INT NOT NULL PRIMARY KEY CHECK(id = 0),
               schema_version INT ) |};
          Format.sprintf {| INSERT INTO migration VALUES ( 0, %i ) |} version;
          {| CREATE TABLE shares (
              key TEXT NOT NULL PRIMARY KEY,
              enabled BOOLEAN DEFAULT true,
              anon_comments_enabled BOOLEAN DEFAULT true,
              anon_comments_locked BOOLEAN DEFAULT false,
              album TEXT)
      |};
        ];
    |]

  let () = assert (version = Array.length migrate_queries)

  let schema_version_query =
    (unit ->! int) @@ {| SELECT schema_version FROM migration LIMIT 1 |}

  let share =
    let open Model.Share in
    let encode
        { key; enabled; anon_comments_enabled; anon_comments_locked; album } =
      Ok (key, enabled, anon_comments_enabled, (anon_comments_locked, album))
    in
    let decode
        (key, enabled, anon_comments_enabled, (anon_comments_locked, album)) =
      Ok { key; enabled; anon_comments_enabled; anon_comments_locked; album }
    in
    let rep = Caqti_type.(tup4 string bool bool (tup2 bool string)) in
    custom ~encode ~decode rep

  let find_share = (string ->? share) @@ "SELECT * FROM shares WHERE key IS ?"
  let new_share () = ()
end

let count_tables =
  Caqti_request.Infix.(Caqti_type.(unit ->! int))
  @@ {|SELECT count(*) FROM sqlite_master WHERE type = 'table';|}

let get_schema_version (module Db : Caqti_lwt.CONNECTION) =
  let* is_empty =
    let+ num_tables = Db.find count_tables () in
    log.debug (fun log -> log "Found %i tables" num_tables);
    num_tables = 0
  in
  if not is_empty then
    let+ version = Db.find Schema.schema_version_query () in
    version
  else Lwt.return (Ok 0)

let migrate_to (module Db : Caqti_lwt.CONNECTION) i =
  log.info (fun log -> log "Migrating to schema version %i" (i + 1));
  try%lwt
    (* We stop the iteration at the first error *)
    Lwt_list.iter_s
      (fun q ->
        Db.exec q ()
        |> Lwt_result.iter_error (fun err -> raise @@ Caqti_error.Exn err))
      Schema.migrate_queries.(i)
    |> Lwt_result.ok
  with Caqti_error.Exn err -> Lwt_result.fail err

(* todo error handling is quite bad here should
   [ ] Precisely log errors
   [x] use a transaction to keep the db in a working state *)
let initialize_or_migrate_db (module Db : Caqti_lwt.CONNECTION) =
  (let* version = get_schema_version (module Db) in
   log.info (fun log ->
       log "Expected/Current schema version %i/%i" Schema.version version);
   let rec apply_migration i () =
     if i < Schema.version then
       let* () = migrate_to (module Db) i in
       apply_migration (i + 1) ()
     else Lwt_result.return true
   in
   if version = Schema.version then Lwt.return (Ok false)
   else Db.with_transaction (apply_migration version))
  |> Lwt_result.map_error (fun err ->
         log.error (fun log ->
             log "An error occurred while migrating the database %a"
               Caqti_error.pp err);
         err)

let log_error err =
  log.warning (fun log -> log "Request failed:\n%a" Caqti_error.pp err)

let log_error_lwt err = Lwt.return @@ log_error err

let provision (module Db : Caqti_lwt.CONNECTION) =
  let open Lwt.Syntax in
  log.info (fun log -> log "Provisionning database");
  let req =
    Caqti_request.Infix.(Caqti_type.(tup2 string string ->. unit))
      {| INSERT INTO shares (key, album) VALUES ( ?, ? ) |}
  in
  Db.exec req ("5F17B4B1-F1B5-492A-A788-6058814DC8B1", "MiniConv")
  |> Lwt_result.iter_error log_error_lwt

let init db =
  initialize_or_migrate_db db >>= function
  | Ok happenned -> if happenned then provision db else Lwt.return ()
  | Error err -> Lwt.fail (Caqti_error.Exn err)

let connect_single ~uri =
  let post_connect (module Db : Caqti_lwt.CONNECTION) =
    match Caqti_driver_info.dialect_tag Db.driver_info with
    | `Sqlite ->
        Db.exec
          Caqti_request.Infix.(
            Caqti_type.Std.(unit ->. unit)
              ~oneshot:true "PRAGMA foreign_keys = ON")
          ()
    | _ -> Lwt.return (Ok ())
  in
  let parsed_uri = Uri.of_string uri in
  Caqti_lwt.connect parsed_uri >>= function
  | Ok db ->
      let open Lwt.Syntax in
      let post = post_connect db |> Lwt_result.map (fun () -> db) in
      let* db = post >|= Result.get_or ~default:db in
      let+ () = init db in
      db
  | Error err ->
      let message =
        Printf.sprintf "Db: cannot create connection for '%s': %s" uri
          (Caqti_error.show err)
      in
      log.error (fun log -> log "%s" message);
      failwith message
