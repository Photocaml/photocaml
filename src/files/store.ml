module Image = Model.Image
module Log = (val Config.sub_log "photocaml.files.store")

let can_read (img : Image.t) = Model.Rights.Image (img, `Read)

let mime_lookup filename =
  let content_type =
    match Magic_mime.lookup filename with
    | "text/html" -> "text/html; charset=utf-8"
    | content_type -> content_type
  in
  [ ("Content-Type", content_type) ]

let from_filesystem =
  let cache = CCCache.lru ~eq:String.equal 256 in
  (* TODO different caches for small images *)
  fun file ->
    let open Lwt.Syntax in
    let* opt =
      CCCache.with_cache cache
        (fun file ->
          Lwt.catch
            (fun () ->
              Lwt_io.(with_file ~mode:Input file) (fun channel ->
                  (* TODO stream *)
                  let%lwt content = Lwt_io.read channel in
                  Some (mime_lookup file, content) |> Lwt.return))
            (fun _exn -> Lwt.return None))
        file
    in
    Option.map_or ~default:(Dream.empty `Not_Found)
      (fun (headers, c) -> Dream.response ~headers c |> Lwt.return)
      opt

let handle ~config request =
  let open Option in
  Option.get_or ~default:(Dream.empty `Bad_Request)
    (let* uuid = Dream.param request "item_key" |> Uuidm.of_string in
     let+ variant = Dream.param request "size" |> Paths.Variant.of_string in
     match%lwt Dream.sql request (Image.find_by_key ~uuid) with
     | Error _ -> Dream.empty `Bad_Request
     | Ok None -> Dream.empty `Not_Found
     | Ok (Some item) ->
         Session.handle_with_authorized_user_exn request (can_read item)
           (fun _ ->
             Log.debug (fun l ->
                 l "Requesting cache for %S" item.source.filename);
             let%lwt path = Cache.get ~config item variant in
             Log.debug (fun l ->
                 l "Serving %S from the filesystem" item.source.filename);
             from_filesystem (Fpath.to_string path)))

let handle_tile ~config request =
  let open Option in
  Option.get_or ~default:(Dream.empty `Bad_Request)
    (let* uuid = Dream.param request "item_key" |> Uuidm.of_string in
     let* x = Dream.param request "x" |> int_of_string_opt in
     let* y = Dream.param request "y" |> int_of_string_opt in
     let+ z = Dream.param request "z" |> int_of_string_opt in
     match%lwt Dream.sql request (Image.find_by_key ~uuid) with
     | Error _ -> Dream.empty `Bad_Request
     | Ok None -> Dream.empty `Not_Found
     | Ok (Some item) ->
         Session.handle_with_authorized_user_exn request (can_read item)
           (fun _ ->
             let%lwt path = Cache.get ~config item Tiles in
             let file = Format.sprintf "%i_%i.jpg" x y in
             let path = Fpath.(path / "tiles_files" / string_of_int z / file) in
             Log.debug (fun l -> l "Serving tile from file: %a" Fpath.pp path);
             from_filesystem (Fpath.to_string path)))
