open Lwt.Syntax
open Lwt.Infix

let cache_type str =
  if String.starts_with ~prefix:"thumb_" str then [ Files.Cache.Thumbnail ]
  else if String.starts_with ~prefix:"full_" str then [ Full; Tiles ]
  else []

let cache db ~(config : Config.t) local_directory path =
  let open Lwt.Syntax in
  let path_in_cache = Filename.concat local_directory path in
  if Sys.file_exists path_in_cache then
    Dream.from_filesystem local_directory path
  else
    let filepath = String.split ~by:Filename.dir_sep path in
    let filepath, last =
      let rec aux (acc, last) = function
        | segment :: [ last ] ->
            let acc = Filename.concat acc segment in
            (acc, last)
        | segment :: (_ :: _ as tl) ->
            let acc = Filename.concat acc segment in
            aux (acc, "") tl
        | [ a ] -> ("", a)
        | [] -> ("", "")
      in
      aux ("", "") filepath
    in
    let source_path = Filename.concat config.data_folder filepath in
    try
      let stats = Unix.stat source_path in
      fun request ->
        let* _ =
          let cache = cache_type last in
          Files.Process.image db ~config ~cache
          @@ Model.Image.(make_source ~config ~path:source_path stats)
        in
        Dream.from_filesystem local_directory path request
    with Sys_error _ -> Dream.not_found

let try_libev () =
  try Lwt_engine.set (new Lwt_engine.libev () :> Lwt_engine.t)
  with Lwt_sys.Not_available _ ->
    Dream.warning (fun log ->
        log
          "Current LWT version lacks support for the 'libev' backend. Running \
           this server with the 'select' backend is not recommended due to the \
           large number of file descriptors used. You should check that lwt is \
           built with libev support. See \
           https://github.com/ocsigen/lwt/issues/740")

let initialize_db_middleware =
  let initialized = ref false in
  fun (inner_handler : Dream.handler) request ->
    let* () =
      if not !initialized then (
        initialized := true;
        Dream.sql request
          Db.init)
      else Lwt.return ()
    in
    inner_handler request

let main (config : Config.t) () =
  Dream.initialize_log ~level:config.log_level ();
  try_libev ();
  Dream.run ~port:8000 ~adjust_terminal:false
  @@ Dream.logger
  @@ (fun inner_handler request ->
       Dream.set_field request Config.field config;
       inner_handler request)
  @@ Dream.sql_pool (Config.database_uri config)
  @@ initialize_db_middleware @@ Dream.router
  @@ List.concat
       [
         [
           (* Dream.get "/cache/**" @@ Dream.static ~loader:(cache db ~config) "cache"; *)
           Dream.get "/static/**" @@ Dream.static "www/static";
           Dream.get "/photos/**" @@ Dream.static "data";
           (* Dream.get "/share/:key/:image" @@ Dream.static "www/static"; *)
           Dream.get "/share/:sharing_key" @@ Share.handler;
         ];
         App.Rooter.routes;
       ]
