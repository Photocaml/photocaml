exception Not_in_library

type t = {
  data_folder : Fpath.t;
  cache_folder : string;
  full_image_max_size : int;
  log_level : Dream.log_level;
  database : string;
}

let default =
  {
    data_folder = Fpath.v "./data";
    cache_folder = "cache";
    full_image_max_size = 1600;
    log_level = `Warning;
    database = "db.sqlite";
  }

let cache_file_permissions = 0o640
let cache_dir_permissions = 0o750
let make log_level data_folder = { default with log_level; data_folder }
let database_uri t = Format.sprintf "sqlite3:%s" t.database

let path_in_library ~config path =
  match Fpath.relativize ~root:config.data_folder path with
  | Some path -> path
  | None -> raise Not_in_library

let field : t Dream.field = Dream.new_field ~name:"config" ()
let from_req req = Option.get_exn_or "No field state." @@ Dream.field req field

module Context = struct
  type nonrec t = { config : t; share_key : string option }

  let make ?share_key config = { config; share_key }
end
