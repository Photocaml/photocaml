open Files
open Model

let log = Cache.log

let cache_type ~config image path =
  log.debug (fun log -> log "Checking type of %a" Fpath.pp path);
  (* todo we could do more fpath *)
  let thumb = Cache.thumbnail_for ~config image in
  log.debug (fun log -> log "Thumbnail path: %a" Fpath.pp thumb);
  if Fpath.equal path thumb then [ Cache.Thumbnail ]
  else
    let full = Cache.full_for ~config image in
    if Fpath.equal path full then [ Cache.Full; Cache.Tiles ] else []

type path_in_cache = { key : string; path : Fpath.t }

let path_in_cache request =
  let path = Dream.target request in
  match Dream.from_path path with
  | "cache" :: key :: path -> { key; path = Fpath.of_segs path }
  | _ -> assert false

let middleware ~(config : Config.t) inner_handler request =
  log.debug (fun log -> log "Cache middleware");
  let path_in_cache = path_in_cache request in
  let real_path =
    Fpath.(config.cache_folder / path_in_cache.key // path_in_cache.path)
  in
  log.debug (fun log -> log "Path: %a" Fpath.pp path_in_cache.path);
  log.debug (fun log ->
      log "Path: %a" Fpath.pp (Fpath.normalize path_in_cache.path));
  if%lwt Lwt_unix.file_exists (Fpath.to_string real_path) then
    inner_handler request
  else (
    log.debug (fun log -> log "Not in cache: %a" Fpath.pp real_path);
    let uuid =
      Uuidm.of_string path_in_cache.key |> Option.get_exn_or "Invalida uuid"
    in
    let%lwt image =
      Dream.sql request (Image.find_by_key ~uuid)
      |> Utils.Error_handling.lwt_log_caqti_error log
    in
    let image = Result.get_exn image |> Option.get_exn_or "" in
    let components = cache_type ~config image real_path in
    let%lwt () = Process.image_cache ~config ~components image in
    inner_handler request)
