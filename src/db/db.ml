module Schema = Schemas.Tables
module Log = (val Config.sub_log "database")
open Result.Infix

let count_tables =
  Caqti_request.Infix.(Caqti_type.(unit ->! int))
  @@ {|SELECT count(*) FROM sqlite_master WHERE type = 'table';|}

let foreign_keys on_off =
  let on_off = match on_off with `On -> "ON" | `Off -> "OFF" in
  Caqti_request.Infix.(Caqti_type.Std.(unit ->. unit))
  @@ Format.sprintf "PRAGMA foreign_keys = %s" on_off

let set_foreign (module Db : Caqti_miou.CONNECTION) on_off =
  match Caqti_driver_info.dialect_tag Db.driver_info with
  | `Sqlite -> Db.exec (foreign_keys on_off) ()
  | _ -> Ok ()

let with_foreign_keys_off db f x =
  let* () = set_foreign db `Off in
  let* result = f x in
  let+ () = set_foreign db `On in
  result

let get_schema_version (module Db : Caqti_miou.CONNECTION) =
  let* is_empty =
    let+ num_tables = Db.find count_tables () in
    Log.debug (fun log -> log "Found %i tables" num_tables);
    num_tables = 0
  in
  if not is_empty then
    let+ version = Db.find Schema.Q.current_version () in
    version
  else Ok 0

let migrate_from config (module Db : Caqti_miou.CONNECTION) i =
  Log.info (fun log -> log "Migrating schema to version %i" (i + 1));
  let mk_query s = Caqti_request.Infix.(Caqti_type.(unit ->. unit)) s in
  try
    let migration =
      Int_map.get i Schema.migrations
      |> Option.get_exn_or (Format.sprintf "No migration for version %i" i)
    in
    let migration =
      Schemas.Migration.Staged.bindings migration |> List.map ~f:snd
    in
    (* We stop the iteration at the first error *)
    List.iter
      ~f:(fun stage ->
        List.iter
          ~f:(function
            | Schemas.Migration.Query q ->
                Db.exec (mk_query q) ()
                |> Result.iter_err (fun err -> raise @@ Caqti_error.Exn err)
            | Process f ->
                f config (module Db)
                |> Result.iter_err (fun err -> raise @@ Caqti_error.Exn err))
          stage)
      migration
    |> Result.return
  with Caqti_error.Exn err -> Error err

let backup_db_sqlite3_forward : (Fpath.t -> unit) ref =
  ref (fun _ -> failwith "Unitialized forward declaration")

let backup_db ~file = !backup_db_sqlite3_forward file

(* todo error handling is quite bad here should
   [ ] Precisely log errors
   [x] use a transaction to keep the db in a working state *)
let initialize_or_migrate_db config ~file (module Db : Caqti_miou.CONNECTION) =
  (let* version = get_schema_version (module Db) in
   Log.info (fun log ->
       log "Expected/Current schema version %i/%i" Schema.version version);
   let rec apply_migration i () =
     if i < Schema.version then
       let* () = migrate_from config (module Db) i in
       apply_migration (i + 1) ()
     else Ok true
   in
   if version = Schema.version then Ok false
   else
     let () = backup_db ~file in
     with_foreign_keys_off
       (module Db)
       Db.with_transaction (apply_migration version))
  |> Result.map_err (fun err ->
      Log.err (fun log ->
          log "An error occurred while migrating the database %a" Caqti_error.pp
            err);
      err)

let log_error err =
  Log.warn (fun log -> log "Request failed:\n%a" Caqti_error.pp err)

let init config (module Db : Caqti_miou.CONNECTION) =
  let _ = set_foreign (module Db) `On in
  let db = (module Db : Caqti_miou.CONNECTION) in
  initialize_or_migrate_db ~file:config.database config db

let connect_pool (config : Config.t) sw =
  let deterministic = Option.is_some config.seed in
  let max_size = if deterministic then 1 else 100 in
  let parsed_uri = Uri.of_string (Config.database_uri config) in
  let pool_config = Caqti_pool_config.create ~max_size () in
  match Caqti_miou_unix.connect_pool ~pool_config ~sw parsed_uri with
  | Ok pool -> pool
  | Error err ->
      Log.err (fun log ->
          log "Failed to establish database connection: %a" Caqti_error.pp err);
      Fmt.failwith "%a" Caqti_error.pp err

let connect_single config sw =
  let parsed_uri = Uri.of_string (Config.database_uri config) in
  match Caqti_miou_unix.connect ~sw parsed_uri with
  | Ok db ->
      ignore @@ init config db;
      db
  | Error _ -> failwith "todo error handling"
