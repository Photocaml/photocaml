let log = Dream.sub_log "photocaml.comment"

let post ~config request =
  let%lwt result =
    match%lwt Dream.form request with
    | `Ok [ ("f_image_key", item_key); ("f_share_key", share_key) ] -> (
        let open Lwt_result.Syntax in
        let open Model in
        let* share = Dream.sql request (Share.of_key ~share_key) in
        match share with
        | Some share ->
            let* authorized =
              Dream.sql request
                (Share.is_image_of_share ~image_key:item_key share)
            in
            if authorized then
              let* () =
                Dream.sql request
                  (Comment.insert ~item_key (User.Anonymous "ulysse"))
              in
              Lwt_result.ok @@ Dream.empty `OK
            else Lwt_result.ok @@ Dream.empty `Unauthorized
        | None -> Lwt_result.ok @@ Dream.empty `Unauthorized)
    | _ -> Lwt_result.ok @@ Dream.empty `Bad_Request
  in
  match result with
  | Ok r -> Lwt.return r
  | Error err ->
      log.debug (fun log -> log "%a" Caqti_error.pp err);
      Dream.empty `Bad_Request
