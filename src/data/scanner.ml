open Lwt.Syntax

let log = Dream.sub_log "photocaml.scanner"

let rec folder_fold ~f_file ~f_dir ~init folder =
  try
    let files = Sys.readdir folder in
    Array.fold_left files ~init ~f:(fun acc file ->
        let file = Filename.concat folder file in
        if Sys.is_directory file then f_dir acc file else f_file acc file)
  with Sys_error msg ->
    log.warning (fun log -> log "%s" msg);
    if String.starts_with ~prefix:"" msg then raise Not_found else init

let list_images ~config ~folder () =
  let f_file acc file =
    log.debug (fun log -> log "Found %s" file);
    if String.equal_caseless ".jpg" @@ Filename.extension file then
      Image.make_source ~config ~path:file Image.Jpg :: acc
    else acc
  in
  let rec f_dir acc folder =
    log.debug (fun log -> log "Moving into %s" folder);
    folder_fold ~f_file ~f_dir ~init:acc folder
  in
  folder_fold ~f_file ~f_dir ~init:[] folder

let full_scan ~(config : Config.t) ?cache ~folder () =
  let images = list_images ~config ~folder () in
  let pool = Lwt_pool.create 5 @@ fun () -> Lwt.return_unit in
  Lwt_list.map_p
    (fun image ->
      Lwt_pool.use pool (fun () -> Process.image ~config ?cache image))
    images

let offline_scan (config : Config.t) warmup folder =
  Dream.initialize_log ~level:config.log_level ();
  (* todo this is very fragile we should at least check that this is a subfolder of the data folder *)
  let folder = if String.equal folder "" then config.data_folder else folder in
  let cache = if warmup then Some [ Cache.Thumbnail; Full; Tiles ] else None in
  Lwt_main.run
  @@ let* _db = Db.connect_single ~uri:(Config.database_uri config) in
     let+ _images = full_scan ~config ?cache ~folder () in
     ()
