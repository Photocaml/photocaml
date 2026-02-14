open Model

(* possible config options:
   - pool size
   - *)
module Log = (val Config.sub_log "photocaml.scanner")

let folder_fold ~f_file ~f_dir ~init folder =
  let special = function "." | "./" | ".." | "../" -> true | _ -> false in
  try
    let files =
      Miou.yield ();
      Sys.readdir @@ Fpath.to_string folder
    in
    Array.fold_left ~init
      ~f:(fun acc basename ->
        let file = Fpath.add_seg folder basename in
        let stats = Miounix.stat file in
        (* todo symbolic links ?*)
        match stats.st_kind with
        | S_DIR when not @@ special basename ->
            let file = Fpath.to_dir_path file in
            f_dir acc file
        | S_REG -> f_file acc file stats
        | _ -> acc)
      files
  with Sys_error msg ->
    Log.warn (fun log -> log "%s" msg);
    init

let list_images ~config:_ ~folder () =
  let f_file (acc_file, acc_dir) file stats =
    Log.debug (fun log -> log "Found %a" Fpath.pp file);

    if Utils.Mime.is_jpeg @@ Fpath.to_string file then
      ((file, stats) :: acc_file, acc_dir)
    else (acc_file, acc_dir)
  in
  let rec f_dir (acc_file, acc_dir) folder =
    Log.debug (fun log -> log "Moving into %a" Fpath.pp folder);
    folder_fold ~f_file ~f_dir ~init:(acc_file, folder :: acc_dir) folder
  in
  folder_fold ~f_file ~f_dir ~init:([], [ folder ]) folder

type in_db = Yes of Image.t | No of Image.source

let get_or_create_local_user ~config ~username db =
  let open Result.Infix in
  let* result =
    Utils.Error_handling.log_caqti_error (module Log)
    @@ Model.Account.find_by_name db ~name:username
  in
  match result with
  | Some account when account.is_local -> Ok account
  | None ->
      Model.Account.create ~config db ~active:true ~local:true ~is_admin:false
        ~username ~email:None ~password:None ()
  | _ ->
      Log.err (fun log -> log "Non-local account %s" username);
      Error `Non_local_account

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
  let open Result.Infix in
  let* img =
    (* TODO we could look for images by album and name instead of using the path
       in the library which feels more prone to subtle issues. *)
    Caqti_miou_unix.Pool.use
      (fun db ->
        Utils.Error_handling.log_caqti_error (module Log)
        @@ Model.Image.find_by_path ~path db)
      caqti_pool
  in
  match img with
  | Some img ->
      Log.info (fun l -> l "Found known image with path %a" Fpath.pp path);
      Ok (Some img)
  | None -> (
      Log.info (fun l -> l "Found new image with path %a" Fpath.pp path);
      let source = Model.Image.make_source ~config ~path:file stats in
      match segs with
      | username :: _ :: _ :: _ -> begin
          let open Result.Infix in
          let* owner =
            Caqti_miou_unix.Pool.use
              (get_or_create_local_user ~config ~username)
              caqti_pool
          in
          let album_path, _filename = Fpath.split_base file in
          let* album =
            Caqti_miou_unix.Pool.use
              (Model.Album.for_local_path ~config owner album_path)
              caqti_pool
          in
          let+ image =
            Caqti_miou_unix.Pool.use
              (Model.Image.for_local_path config owner album file source)
              caqti_pool
          in
          let () =
            Process_queue.push (Initial_processing image.id) (fun () ->
                Log.info (fun l -> l "Processing image %a" Fpath.pp path);
                let dest_dir = Paths.Managed.item ~config image () in
                Process.on_scan ~config ~dest_dir ~cache image)
          in
          Option.some image
        end
      | _ ->
          Log.err (fun log -> log "Invalid item path %a" Fpath.pp path);
          Ok None)
(* Lwt_result.ok (Process.source db ~config ?cache image) *)

let full_scan pool ~(config : Config.t) ~cache ~folder () =
  (* TODO Use a stream *)
  let images, _folders = list_images ~config ~folder () in
  let l =
    List.map
      ~f:(fun (file, stats) ->
        add_or_update_item ~config ~cache pool file stats)
      images
  in
  Lwt.return @@ Result.flatten_l l

let offline_scan cli_options warmup folder =
  Miou_unix.run @@ fun () ->
  Config.with_rng cli_options @@ fun config ->
  Caqti_miou.Switch.run @@ fun switch ->
  let folder = Option.value ~default:config.Config.library_folder folder in
  Log.info (fun log ->
      log "Scanning folder %a, library folder is %a" Fpath.pp folder Fpath.pp
        config.library_folder);
  let cache =
    if warmup then [ Paths.Variant.Thumbnail; Full; Tiles ]
    else [ Paths.Variant.Thumbnail ]
  in
  let pool = Db.connect_pool config switch in
  let valid_path =
    let is_in_library = Fpath.is_rooted ~root:config.library_folder folder in
    if not is_in_library then (
      Log.err (fun log -> log "%a is not in the library" Fpath.pp folder);
      false)
    else
      let exists = Miounix.file_exists folder in
      if not exists then (
        Log.err (fun log -> log "%a does not exist" Fpath.pp folder);
        false)
      else
        let stats = Miounix.stat folder in
        Equal.poly stats.st_kind S_DIR
  in
  if not valid_path then begin
    Log.err (fun log ->
        log "%a is not the path to a folder of the library %a" Fpath.pp folder
          Fpath.pp config.library_folder);
    ()
  end
  else
    let _ = Caqti_miou_unix.Pool.use (Db.init config) pool in
    let _images = full_scan pool ~config ~cache ~folder () in
    Process_queue.run_queue ()
