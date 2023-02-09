open Lwt.Syntax

let log = Dream.sub_log "photocaml.scanner"

let rec folder_fold ~f_file ~f_dir ~init folder =
  (* todo use nftw ? *)
  try
    let files = Sys.readdir folder in
    Array.fold_left files ~init ~f:(fun acc file ->
        let file = Filename.concat folder file in
        let stats = Unix.stat file in
        match stats.st_kind with
        | S_DIR -> f_dir acc file
        | S_REG -> f_file acc file stats
        | _ -> [])
  with Sys_error msg ->
    log.warning (fun log -> log "%s" msg);
    if String.starts_with ~prefix:"" msg then raise Not_found else init

let list_images ~config ~folder () =
  let f_file acc file stats =
    log.debug (fun log -> log "Found %s" file);
    if String.equal_caseless ".jpg" @@ Filename.extension file then
      Model.Image.(make_source ~config ~path:file stats) :: acc
    else acc
  in
  let rec f_dir acc folder =
    log.debug (fun log -> log "Moving into %s" folder);
    folder_fold ~f_file ~f_dir ~init:acc folder
  in
  folder_fold ~f_file ~f_dir ~init:[] folder

let full_scan db ~(config : Config.t) ?cache ~folder () =
  let images = list_images ~config ~folder () in
  let pool = Lwt_pool.create 5 @@ fun () -> Lwt.return_unit in
  Lwt_list.map_p
    (fun image ->
      Lwt_pool.use pool (fun () -> Process.image db ~config ?cache image))
    images

let offline_scan (config : Config.t) warmup folder =
  Dream.initialize_log ~level:config.log_level ();
  (* todo this is very fragile we should at least check that this is a subfolder of the data folder *)
  let folder = if String.equal folder "" then config.data_folder else folder in
  let cache = if warmup then Some [ Cache.Thumbnail; Full; Tiles ] else None in
  Lwt_main.run
  @@ let* db = Db.connect_single ~uri:(Config.database_uri config) in
     let+ _images = full_scan db ~config ?cache ~folder () in
     ()
