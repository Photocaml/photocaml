module Schema = Schemas.Tables

let log = Config.sub_log "database"

open Lwt_result.Syntax
open Lwt.Infix

let count_tables =
  Caqti_request.Infix.(Caqti_type.(unit ->! int))
  @@ {|SELECT count(*) FROM sqlite_master WHERE type = 'table';|}

let foreign_keys on_off =
  let on_off = match on_off with `On -> "ON" | `Off -> "OFF" in
  Caqti_request.Infix.(Caqti_type.Std.(unit ->. unit))
  @@ Format.sprintf "PRAGMA foreign_keys = %s" on_off

let set_foreign (module Db : Caqti_lwt.CONNECTION) on_off =
  match Caqti_driver_info.dialect_tag Db.driver_info with
  | `Sqlite -> Db.exec (foreign_keys on_off) ()
  | _ -> Lwt.return (Ok ())

let with_foreign_keys_off db f x =
  let%lwt _ = set_foreign db `Off in
  let%lwt result = f x in
  let%lwt _ = set_foreign db `On in
  Lwt.return result

let get_schema_version (module Db : Caqti_lwt.CONNECTION) =
  let* is_empty =
    let+ num_tables = Db.find count_tables () in
    log.debug (fun log -> log "Found %i tables" num_tables);
    num_tables = 0
  in
  if not is_empty then
    let+ version = Db.find Schema.Q.current_version () in
    version
  else Lwt.return (Ok 0)

let migrate_from config (module Db : Caqti_lwt.CONNECTION) i =
  log.info (fun log -> log "Migrating to schema version %i" (i + 1));
  let mk_query s = Caqti_request.Infix.(Caqti_type.(unit ->. unit)) s in
  try%lwt
    let migration =
      Int_map.get i Schema.migrations
      |> Option.get_exn_or (Format.sprintf "No migration for version %i" i)
    in
    let migration =
      Schemas.Migration.Staged.bindings migration |> List.map ~f:snd
    in
    (* We stop the iteration at the first error *)
    Lwt_list.iter_s
      (fun stage ->
        Lwt_list.iter_s
          (function
            | Schemas.Migration.Query q ->
                Db.exec (mk_query q) ()
                |> Lwt_result.iter_error (fun err ->
                       raise @@ Caqti_error.Exn err)
            | Process f ->
                f config (module Db)
                |> Lwt_result.iter_error (fun err ->
                       raise @@ Caqti_error.Exn err))
          stage)
      migration
    |> Lwt_result.ok
  with Caqti_error.Exn err -> Lwt_result.fail err

let backup_db_sqlite3_forward : (Fpath.t -> unit Lwt.t) ref =
  ref (fun _ -> failwith "Unitialized forward declaration")

let backup_db ~file = !backup_db_sqlite3_forward file

(* todo error handling is quite bad here should
   [ ] Precisely log errors
   [x] use a transaction to keep the db in a working state *)
let initialize_or_migrate_db config ~file (module Db : Caqti_lwt.CONNECTION) =
  (let* version = get_schema_version (module Db) in
   log.info (fun log ->
       log "Expected/Current schema version %i/%i" Schema.version version);
   let rec apply_migration i () =
     if i < Schema.version then
       let* () = migrate_from config (module Db) i in
       apply_migration (i + 1) ()
     else Lwt_result.return true
   in
   if version = Schema.version then Lwt.return (Ok false)
   else
     let%lwt () = backup_db ~file in
     with_foreign_keys_off
       (module Db)
       Db.with_transaction (apply_migration version))
  |> Lwt_result.map_error (fun err ->
         log.error (fun log ->
             log "An error occurred while migrating the database %a"
               Caqti_error.pp err);
         err)

let log_error err =
  log.warning (fun log -> log "Request failed:\n%a" Caqti_error.pp err)

let log_error_lwt err = Lwt.return @@ log_error err

let provision (module Db : Caqti_lwt.CONNECTION) =
  log.info (fun log -> log "Provisionning database");
  Lwt_result.return ()

let init config (module Db : Caqti_lwt.CONNECTION) =
  let%lwt _ = set_foreign (module Db) `On in
  let db = (module Db : Caqti_lwt.CONNECTION) in
  initialize_or_migrate_db ~file:config.database config db >>= function
  | Ok _ -> Lwt.return ()
  | Error err -> Lwt.fail (Caqti_error.Exn err)

let connect_pool (config : Config.t) =
  let deterministic = Option.is_some config.seed in
  let max_size = if deterministic then 1 else 100 in
  let parsed_uri = Uri.of_string (Config.database_uri config) in
  let pool_config = Caqti_pool_config.create ~max_size () in
  match Caqti_lwt_unix.connect_pool ~pool_config parsed_uri with
  | Ok pool -> pool
  | Error err ->
      log.error (fun log ->
          log "Failed to establish database connection: %a" Caqti_error.pp err);
      raise @@ Caqti_error.Exn err

let connect_single config =
  let parsed_uri = Uri.of_string (Config.database_uri config) in
  match%lwt Caqti_lwt_unix.connect parsed_uri with
  | Ok db -> Lwt.map (fun () -> db) (init config db)
  | Error _ -> failwith "todo error handling"
