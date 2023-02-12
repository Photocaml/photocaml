open Lwt.Syntax
open Model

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
        | _ -> ([], []))
  with Sys_error msg ->
    log.warning (fun log -> log "%s" msg);
    if String.starts_with ~prefix:"" msg then raise Not_found else init

let list_images ~config ~folder () =
  let f_file (acc_file, acc_dir) file stats =
    log.debug (fun log -> log "Found %s" file);
    if String.equal_caseless ".jpg" @@ Filename.extension file then
      (Model.Image.(make_source ~config ~path:file stats) :: acc_file, acc_dir)
    else (acc_file, acc_dir)
  in
  let rec f_dir (acc_file, acc_dir) folder =
    log.debug (fun log -> log "Moving into %s" folder);
    folder_fold ~f_file ~f_dir ~init:(acc_file, folder :: acc_dir) folder
  in
  folder_fold ~f_file ~f_dir ~init:([], [ folder ]) folder

type in_db = Yes of Image.t | No of Image.source

let full_scan pool ~(config : Config.t) ?cache ~folder () =
  let images, folders = list_images ~config ~folder () in
  let lwt_pool = Lwt_pool.create 10 @@ fun () -> Lwt.return_unit in
  (* Add the folders as albums in the database *)
  let%lwt () =
    Lwt_list.iter_p
      (fun folder ->
        Lwt_pool.use lwt_pool (fun () ->
            let* () = Album.make ~config pool folder in
            Lwt.return ()))
      folders
  in
  (* And then the images *)
  let%lwt l =
    Lwt_list.map_p
      (fun image ->
        Lwt_pool.use lwt_pool (fun () ->
            Lwt_result.ok (Process.source pool ~config ?cache image)))
      images
  in
  Lwt.return @@ Result.flatten_l l

let offline_scan (config : Config.t) warmup folder =
  Dream.initialize_log ~level:config.log_level ();
  (* todo this is very fragile we should at least check that this is a subfolder of the data folder *)
  let folder = if String.equal folder "" then config.data_folder else folder in
  let cache = if warmup then Some [ Cache.Thumbnail; Full; Tiles ] else None in
  let pool = Db.connect_single ~uri:(Config.database_uri config) in
  Lwt_main.run
  @@ let* _ = Caqti_lwt.Pool.use (fun db -> Lwt_result.ok @@ Db.init db) pool in
     let+ images = full_scan pool ~config ?cache ~folder () in
     ignore images
