open Lwt.Syntax
open Model

(* possible config options:
   - pool size
   - *)
let log = Config.sub_log "photocaml.scanner"

let folder_fold ~f_file ~f_dir ~init folder =
  let special = function "." | "./" | ".." | "../" -> true | _ -> false in
  try
    let files = Lwt_unix.files_of_directory @@ Fpath.to_string folder in
    Lwt_stream.fold_s
      (fun basename acc ->
        let file = Fpath.add_seg folder basename in
        let%lwt stats = Lwt_unix.stat @@ Fpath.to_string file in
        (* todo symbolic links ?*)
        match stats.st_kind with
        | S_DIR when not @@ special basename ->
            let file = Fpath.to_dir_path file in
            f_dir acc file
        | S_REG -> f_file acc file stats
        | _ -> Lwt.return acc)
      files init
  with Sys_error msg ->
    log.warning (fun log -> log "%s" msg);
    if String.starts_with ~prefix:"" msg then raise Not_found
    else Lwt.return init

let list_images ~config ~folder () =
  let f_file (acc_file, acc_dir) file stats =
    log.debug (fun log -> log "Found %a" Fpath.pp file);
    Lwt.return
    @@
    if String.equal_caseless ".jpg" @@ Fpath.get_ext file then
      (Model.Image.(make_source ~config ~path:file stats) :: acc_file, acc_dir)
    else (acc_file, acc_dir)
  in
  let rec f_dir (acc_file, acc_dir) folder =
    log.debug (fun log -> log "Moving into %a" Fpath.pp folder);
    folder_fold ~f_file ~f_dir ~init:(acc_file, folder :: acc_dir) folder
  in
  folder_fold ~f_file ~f_dir ~init:([], [ folder ]) folder

type in_db = Yes of Image.t | No of Image.source

let full_scan pool ~(config : Config.t) ?cache:_ ~folder () =
  let%lwt images, folders = list_images ~config ~folder () in
  let deterministic = Option.is_some config.seed in
  let size = if deterministic then 1 else 10 in
  let lwt_pool = Lwt_pool.create size @@ fun () -> Lwt.return_unit in
  (* Add the folders as albums in the database *)
  let%lwt () =
    Lwt_list.iter_p
      (fun folder ->
        Lwt_pool.use lwt_pool @@ fun () ->
        Caqti_lwt_unix.Pool.use
          (fun db ->
            let open Lwt_result.Syntax in
            let* album = Album.make ~config db folder in
            match album with
            | None -> Lwt_result.return ()
            | Some album ->
                let key = Utils.Uuid.new_random_uuid_v4 () in
                log.info (fun log ->
                    let path =
                      Option.get_exn_or "Scanner: album should have a path"
                        album.path_in_library
                    in
                    log "New share: %a -> %a" Utils.Uuid.pp key Fpath.pp path);
                Share.insert db ~key ~album)
          pool
        |> Lwt_result.iter (fun () -> Lwt.return ()))
      folders
  in
  (* And then the images *)
  let%lwt l =
    Lwt_list.map_p
      (fun _image ->
        Lwt_pool.use lwt_pool (fun () ->
            Caqti_lwt_unix.Pool.use
              (fun _db ->
                assert false
                (* Lwt_result.ok (Process.source db ~config ?cache image) *))
              pool))
      images
  in
  Lwt.return @@ Result.flatten_l l

let offline_scan (config : Config.t) warmup folder =
  log.info (fun log ->
      log "Scanning folder %a, library folder is %a" Fpath.pp folder Fpath.pp
        config.library_folder);
  let folder =
    let root = config.library_folder in
    (* todo: error out when not in the library folder *)
    if Fpath.is_rooted ~root folder then folder else root
  in
  let cache =
    if warmup then Some [ Paths.Variant.Thumbnail; Full; Tiles ] else None
  in
  let pool = Db.connect_pool config in
  Lwt_main.run
  @@ let* _ =
       Caqti_lwt_unix.Pool.use
         (fun db -> Lwt_result.ok @@ Db.init config db)
         pool
     in
     let* images = full_scan pool ~config ?cache ~folder () in
     let+ _ =
       Caqti_lwt_unix.Pool.use (* todo should be optional*) Db.provision pool
     in
     ignore images
