open Lwt.Syntax
open Model

(* possible config options:
   - pool size
   - *)
let log = Config.sub_log "photocaml.scanner"

let folder_fold ~f_file ~f_dir ~init folder =
  let special = function "." | "./" | ".." | "../" -> true | _ -> false in
  try%lwt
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
    Lwt.return init

let list_images ~config:_ ~folder () =
  let f_file (acc_file, acc_dir) file stats =
    log.debug (fun log -> log "Found %a" Fpath.pp file);

    if Utils.Mime.is_jpeg @@ Fpath.to_string file then
      Lwt.return ((file, stats) :: acc_file, acc_dir)
    else Lwt.return (acc_file, acc_dir)
  in
  let rec f_dir (acc_file, acc_dir) folder =
    log.debug (fun log -> log "Moving into %a" Fpath.pp folder);
    folder_fold ~f_file ~f_dir ~init:(acc_file, folder :: acc_dir) folder
  in
  folder_fold ~f_file ~f_dir ~init:([], [ folder ]) folder

type in_db = Yes of Image.t | No of Image.source

let get_or_create_local_user ~config ~username db =
  let open Lwt_result.Syntax in
  let* result =
    Utils.Error_handling.lwt_log_caqti_error log
    @@ Model.Account.find_by_name db ~name:username
  in
  match result with
  | Some account when account.is_local -> Lwt_result.return account
  | None ->
      Model.Account.create ~config db ~active:true ~local:true ~is_admin:false
        ~username ~email:None ~password:None ()
  | _ ->
      log.error (fun log -> log "Non-local account %s" username);
      Lwt.return (Error `Non_local_account)

let add_or_update_item ~config ~cache caqti_pool file stats =
  (* According to the [hierarchy](../../doc/library_hierarchy.md) :
      - The first segment of the image path is the owner's username.
      - The last folder segment of the image path is the album's name.

    User managed albums are uniquely identified by their path in the library. *)
  let path =
    let path_in_library = Some (Config.path_in_library ~config file) in
    Option.get_exn_or "local files should have a  path in library"
      path_in_library
  in
  let segs = Fpath.segs path in
  let open Lwt_result.Syntax in
  let* img =
    (* TODO we could look for images by album and name instead of using the path
       in the library which feels more prone to subtle issues. *)
    Caqti_lwt_unix.Pool.use
      (fun db ->
        Utils.Error_handling.lwt_log_caqti_error log
        @@ Model.Image.find_by_path ~path db)
      caqti_pool
  in
  match img with
  | Some img ->
      log.info (fun l -> l "Found known image with path %a" Fpath.pp path);
      Lwt_result.return (Some img)
  | None -> (
      log.info (fun l -> l "Found new image with path %a" Fpath.pp path);
      Model.Image.make_source ~config ~path:file stats
      |> Fun.flip Lwt.bind @@ fun (source : Types.Item.source) ->
         match segs with
         | username :: _ :: _ :: _ -> begin
             let open Lwt_result.Syntax in
             let* owner =
               Caqti_lwt_unix.Pool.use
                 (get_or_create_local_user ~config ~username)
                 caqti_pool
             in
             let album_path, _filename = Fpath.split_base file in
             let* album =
               Caqti_lwt_unix.Pool.use
                 (Model.Album.for_local_path ~config owner album_path)
                 caqti_pool
             in
             let get_metadata () = Process.get_metadata file in
             let+ image =
               Caqti_lwt_unix.Pool.use
                 (Model.Image.for_local_path config owner album ~get_metadata
                    source)
                 caqti_pool
             in
             let () =
               Process_queue.push (Initial_processing image.id) (fun () ->
                   log.info (fun l -> l "Processing image %a" Fpath.pp path);
                   let dest_dir = Paths.Managed.item ~config image () in
                   Process.on_scan ~config ~dest_dir ~cache image)
             in
             Option.some image
           end
         | _ ->
             log.error (fun log -> log "Invalid item path %a" Fpath.pp path);
             Lwt_result.return None)
(* Lwt_result.ok (Process.source db ~config ?cache image) *)

let full_scan pool ~(config : Config.t) ~cache ~folder () =
  (* TODO Use a stream *)
  let%lwt images, _folders = list_images ~config ~folder () in
  let deterministic = Option.is_some config.seed in
  let size = if deterministic then 1 else Domain.recommended_domain_count () in
  let lwt_pool = Lwt_pool.create size @@ fun () -> Lwt.return_unit in
  let%lwt l =
    Lwt_list.map_p
      (fun (file, stats) ->
        Lwt_pool.use lwt_pool (fun () ->
            add_or_update_item ~config ~cache pool file stats))
      images
  in
  Lwt.return @@ Result.flatten_l l

let offline_scan (config : Config.t) warmup folder =
  Utils.try_libev log ();
  let folder = Option.value ~default:config.library_folder folder in
  log.info (fun log ->
      log "Scanning folder %a, library folder is %a" Fpath.pp folder Fpath.pp
        config.library_folder);
  let cache =
    if warmup then [ Paths.Variant.Thumbnail; Full; Tiles ]
    else [ Paths.Variant.Thumbnail ]
  in
  let pool = Db.connect_pool config in
  Lwt_main.run
  @@
  let%lwt valid_path =
    let is_in_library = Fpath.is_rooted ~root:config.library_folder folder in
    if not is_in_library then (
      log.error (fun log -> log "%a is not in the library" Fpath.pp folder);
      Lwt.return false)
    else
      let s_folder = Fpath.to_string folder in
      let* exists = Lwt_unix.file_exists s_folder in
      if not exists then (
        log.error (fun log -> log "%a does not exist" Fpath.pp folder);
        Lwt.return false)
      else
        let+ stats = Lwt_unix.stat s_folder in
        Equal.poly stats.st_kind S_DIR
  in
  if not valid_path then begin
    log.error (fun log ->
        log "%a is not the path to a folder of the library %a" Fpath.pp folder
          Fpath.pp config.library_folder);
    Lwt.return ()
  end
  else
    let* _ =
      Caqti_lwt_unix.Pool.use
        (fun db -> Lwt_result.ok @@ Db.init config db)
        pool
    in
    let* images = full_scan pool ~config ~cache ~folder () in
    let+ () = Process_queue.wait_for_current () in
    ignore images
