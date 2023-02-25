open Lwt.Syntax
open Lwt.Infix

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
        Dream.sql request Db.init)
      else Lwt.return ()
    in
    inner_handler request

let stop : unit Lwt_mvar.t = Lwt_mvar.create_empty ()

(*
   For more thorough protection, generate CSRF tokens with Dream.csrf_token, send them to the client (for instance, in <meta> tags of a single-page application), and require their presence in an X-CSRF-Token: header. *)
let main (config : Config.t) single () =
  let single_middleware =
    if single then (* If single, we stop after the first request *)
      fun m req ->
      let* () = Lwt_mvar.put stop () in
      m req
    else Dream.no_middleware
  in
  Dream.initialize_log ~level:config.log_level ();
  try_libev ();
  Dream.run (*~interface:"0.0.0.0"*)
    ~port:8000 ~adjust_terminal:false ~stop:(Lwt_mvar.take stop)
  @@ Dream.logger
  @@ (fun inner_handler request ->
       Dream.set_field request Config.field config;
       inner_handler request)
  @@ Dream.sql_pool (Config.database_uri config)
  @@ initialize_db_middleware @@ single_middleware
  @@ Dream.router
       [
         Dream.get "/favicon.ico" @@ Dream.not_found;
         Dream.get "/static/**" @@ Dream.static "www/static";
         Dream.scope "/cache" [ Cache.middleware ]
           [ Dream.get "/**" @@ Dream.static "cache" ];
         Dream.scope "/" [ Dream.sql_sessions ]
           [
             Dream.scope "/share" []
               [ Dream.get "/:sharing_key" @@ Share.handler ];
             Dream.scope "/api" []
               [
                 Dream.post "/comment/post" @@ Comment.post ~config;
                 Dream.get "/comments/:item_key" @@ Comment.list;
               ];
             Dream.get "/comments/form/:item_key" @@ Comment.show;
             Dream.get "/comments/form" @@ Dream.not_found;
             Dream.get "/comments/form/**" @@ Dream.not_found;
             Dream.get "/**" (fun req -> Views.Album.get_images_handler req);
           ];
       ]
