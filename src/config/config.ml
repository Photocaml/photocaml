type t = {
  data_folder : string;
  cache_folder : string;
  full_image_max_size : int;
}

let default =
  { data_folder = "data"; cache_folder = "cache"; full_image_max_size = 1600 }

let cache_file_permissions = 0o640
let cache_dir_permissions = 0o750

(* todo: log config *)
let () = Dream.initialize_log ~level:`Debug ()
