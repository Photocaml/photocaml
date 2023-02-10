open Lwt.Syntax

let log = Dream.sub_log "photocaml.share"

let handler (request : Dream.request) =
  let config = Config.from_req request in
  let key = Dream.param request "sharing_key" in
  log.debug (fun log -> log "Requested %s" key);
  let* share =
    Dream.sql request (fun (module DB : Caqti_lwt.CONNECTION) ->
        let+ share = DB.find_opt Model.Share.find_share key in
        match share with
        | Ok (Some share) ->
            log.debug (fun log -> log "Found the share. Album = %s" share.album);
            Some share
        | Ok None -> None
        | Error err ->
            Db.log_error err;
            None)
  in
  match share with
  | Some share ->
      Dream.sql request (fun db ->
          App.Album_view.get_images db ~config [ share.album ])
  | None -> Dream.not_found request
