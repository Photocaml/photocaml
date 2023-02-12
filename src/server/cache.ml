open Files
open Model

let log = Cache.log

let cache_type ~config image path =
  log.debug (fun log -> log "Checking type of %S" path);
  if String.(Cache.thumbnail_for ~config ~image = path) then [ Cache.Thumbnail ]
  else if String.(Cache.full_for ~config ~image = path) then
    [ Cache.Full; Cache.Tiles ]
  else []

let middleware inner_handler request =
  log.debug (fun log -> log "Cache middleware");
  let path = Dream.target request in
  let config = Config.from_req request in
  let%lwt exists = Lwt_unix.file_exists path in
  if not exists then
    match Dream.from_path path with
    | "cache" :: key :: file :: _ ->
        let%lwt image =
          Dream.sql request (fun (module Db : Caqti_lwt.CONNECTION) ->
              Db.find Image.Query.select_by_key key)
        in
        let image = Result.get_exn image in
        let components =
          cache_type ~config image
            (Dream.to_path ~relative:true [ config.cache_folder; key; file ])
        in
        let%lwt () = Process.image_cache ~config ~components image in
        inner_handler request
    | _ -> assert false
  else inner_handler request
