exception Not_in_library

type t = {
  base_url : string;
  data_folder : Fpath.t;
  library_folder : Fpath.t;
  cache_folder : Fpath.t;
  full_image_max_size : int;
  thumb_max_size : int;
  log_level : Dream.log_level;
  database : Fpath.t;
  seed : string option;
  invite_code : string option;
}

let default =
  let data_folder = Fpath.v "data" in
  {
    base_url = "https://www.example.com";
    data_folder;
    library_folder = Fpath.v "library";
    cache_folder = Fpath.v "cache";
    full_image_max_size = 1600;
    thumb_max_size = 250;
    log_level = `Warning;
    database = Fpath.(data_folder / "db.sqlite");
    seed = None;
    invite_code = None;
  }

let cache_file_permissions = 0o640
let cache_dir_permissions = 0o750

let sub_logs : (Dream.log_level option * string) list ref =
  ref [ (None, "dream.logger") ]

let sub_log ?level name =
  let log = Dream.sub_log name in
  sub_logs := (level, name) :: !sub_logs;
  log

let log = sub_log "photocaml.config"

let make log_level seed library_folder =
  let () =
    match seed with Some seed -> Uuidm.init ~seed () | None -> Uuidm.init ()
  in
  Dream.initialize_log ~level:log_level ();
  List.iter !sub_logs ~f:(fun (level, log) ->
      let level = Option.get_or ~default:log_level level in
      Dream.set_log_level log level);
  { default with log_level; seed; library_folder }

let database_uri t = Format.sprintf "sqlite3:%a" Fpath.pp t.database
let is_deterministic t = Option.is_some t.seed

let temp_dir =
  let system_temp_dir = Fpath.v (Filename.get_temp_dir_name ()) in
  let dir_path = Fpath.(system_temp_dir / "photocaml") in
  let dir = Fpath.to_string dir_path in
  let open Lwt.Syntax in
  let* exits = Lwt_unix.file_exists dir in
  let+ () = if not exits then Lwt_unix.mkdir dir 0o700 else Lwt.return_unit in
  let () = log.debug (fun log -> log "Temp directory: %S" dir) in
  dir_path

let path_in_library ~config path =
  match Fpath.relativize ~root:config.library_folder path with
  | Some path -> path
  | None -> raise Not_in_library

let field : t Dream.field = Dream.new_field ~name:"config" ()
let from_req req = Option.get_exn_or "No field state." @@ Dream.field req field

let valid_invite t code =
  match t.invite_code with None -> true | Some c -> String.equal c code

module Context = struct
  type nonrec t = { config : t; share_key : string option }

  let make ?share_key config = { config; share_key }
end
