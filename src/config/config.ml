type t = {
  data_folder : string;
  cache_folder : string;
  full_image_max_size : int;
  log_level : Dream.log_level;
  database : string;
}

let default =
  {
    data_folder = "data";
    cache_folder = "cache";
    full_image_max_size = 1600;
    log_level = `Warning;
    database = "db.sqlite";
  }

let cache_file_permissions = 0o640
let cache_dir_permissions = 0o750
let make log_level data_folder = { default with log_level; data_folder }
let database_uri t = Format.sprintf "sqlite3:%s" t.database
let field : t Dream.field = Dream.new_field ~name:"config" ()
let from_req req = Option.get_exn_or "No field config." @@ Dream.field req field
