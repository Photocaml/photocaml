exception Not_in_library

module Cli_options = struct
  type t = {
    log_level : Logs.level;
    seed : string option;
    library_folder : Fpath.t;
  }

  let make log_level seed library_folder = { log_level; seed; library_folder }
end

type t = {
  base_url : string;
  secret : string;
  data_folder : Fpath.t;
  library_folder : Fpath.t;
  cache_folder : Fpath.t;
  full_image_max_size : int;
  thumb_max_size : int;
  log_level : Logs.level;
  database : Fpath.t;
  seed : string option;
  invite_code : string option;
}

let gen_secret () = Mirage_crypto_rng.generate 32

let initial () =
  let data_folder = Fpath.v "data" in
  let base_url = Option.get_or ~default:"https://exemple.fr" File.base_url in
  let secret = Option.get_lazy gen_secret File.secret in
  {
    base_url;
    data_folder;
    secret;
    library_folder = Fpath.v "library";
    cache_folder = Fpath.v "cache";
    full_image_max_size = 1600;
    thumb_max_size = 320;
    log_level = Warning;
    database = Fpath.(data_folder / "db.sqlite");
    seed = None;
    invite_code = None;
  }

let cache_file_permissions = 0o640
let cache_dir_permissions = 0o750

let sub_logs : (Logs.level option * Logs.src) list ref =
  ref [ (None, Vif_core.src) ]

let sub_log ?doc ?level name =
  let src = Logs.Src.create ?doc name in
  let log = Logs.src_log src in
  sub_logs := (level, src) :: !sub_logs;
  log

module Log = (val sub_log "photocaml.config")

let make { Cli_options.log_level; seed; library_folder } =
  let initial = initial () in
  (* we probably need to set the log reporter here *)
  Logs.set_level ~all:true (Some log_level);
  Logs.set_reporter @@ Vif.reporter ~sources:None ~ppf:Format.stderr;
  List.iter !sub_logs ~f:(function
    | Some level, src -> Logs.Src.set_level src (Some level)
    | _ -> ());
  { initial with log_level; seed; library_folder }

let with_rng ({ Cli_options.seed; _ } as options) f =
  match seed with
  | None ->
      let g = Mirage_crypto_rng_miou_unix.Pfortuna.create () in
      let () =
        Option.iter (Mirage_crypto_rng_miou_unix.Pfortuna.reseed ~g) seed
      in
      let rng = Mirage_crypto_rng_miou_unix.(initialize ~g (module Pfortuna)) in
      Miou.protect
        (fun () -> f (make options))
        ~on_cancellation:Fun.id
        ~finally:(fun ~cancelled:_ -> Mirage_crypto_rng_miou_unix.kill rng)
  | Some seed ->
      (* For testing purposes only ! *)
      Mirage_crypto_rng.create ~seed (module Mirage_crypto_rng.Fortuna)
      |> Mirage_crypto_rng.set_default_generator;
      f (make options)

let database_uri t = Format.sprintf "sqlite3:%a" Fpath.pp t.database
let is_deterministic t = Option.is_some t.seed

let temp_dir =
  let system_temp_dir = Fpath.v (Filename.get_temp_dir_name ()) in
  let dir_path = Fpath.(system_temp_dir / "photocaml") in
  let dir = Fpath.to_string dir_path in
  let () =
    try Unix.mkdir dir 0o700 with Unix.Unix_error (EEXIST, _, _) -> ()
  in
  let () = Log.debug (fun m -> m "Temp directory: %S" dir) in
  dir_path

let path_in_library ~config path =
  match Fpath.relativize ~root:config.library_folder path with
  | Some path -> path
  | None -> raise Not_in_library

let valid_invite t code =
  match t.invite_code with None -> true | Some c -> String.equal c code
