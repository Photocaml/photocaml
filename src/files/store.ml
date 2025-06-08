module Image = Model.Image

let log = Config.sub_log "photocaml.files.store"
let can_read (img : Image.t) = Model.Rights.Image (img, `Read)

let mime_lookup filename =
  let content_type =
    match Magic_mime.lookup filename with
    | "text/html" -> "text/html; charset=utf-8"
    | content_type -> content_type
  in
  [ ("Content-Type", content_type) ]

let from_filesystem file =
  Lwt.catch
    (fun () ->
      Lwt_io.(with_file ~mode:Input file) (fun channel ->
          (* TODO stream *)
          (* TODO cache *)
          let%lwt content = Lwt_io.read channel in
          Dream.response ~headers:(mime_lookup file) content |> Lwt.return))
    (fun _exn -> Dream.empty `Not_Found)

let handle ~config request =
  let open Option in
  Option.get_or ~default:(Dream.empty `Bad_Request)
    (let* uuid = Dream.param request "item_key" |> Uuidm.of_string in
     let+ _size = Dream.param request "size" |> Cache.component_of_string in
     match%lwt Dream.sql request (Image.find_by_key ~uuid) with
     | Error _ -> Dream.empty `Bad_Request
     | Ok None -> Dream.empty `Not_Found
     | Ok (Some img) ->
         Session.handle_with_user_if_authorized request (can_read img) (fun _ ->
             let path = Cache.thumbnail_for ~config img in
             from_filesystem (Fpath.to_string path)))
