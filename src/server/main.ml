open Lwt.Syntax
open Lwt.Infix

let log = Dream.sub_log "photocaml.server_main"

let try_libev () =
  try Lwt_engine.set (new Lwt_engine.libev () :> Lwt_engine.t)
  with Lwt_sys.Not_available _ ->
    Dream.warning (fun log ->
        log
          "Current LWT version lacks support for the 'libev' backend. Running \
           this server with the 'select' backend is not recommended due to the \
           ge number of file descriptors used. You should check that lwt is \
           built with libev support. See \
           https://github.com/ocsigen/lwt/issues/740")

let initialize_db_middleware =
  let initialized = ref false in
  fun (inner_handler : Dream.handler) request ->
    let%lwt () =
      if not !initialized then (
        initialized := true;
        let%lwt () = Dream.sql request Db.init in
        let%lwt shares = Dream.sql request Model.Share.get_all in
        Result.map_or ~default:Lwt.return_unit
          (fun shares ->
            List.iter shares ~f:(fun (s : Model.Share.t) ->
                log.info (fun log -> log "%s" s.key));
            Lwt.return ())
          shares)
      else Lwt.return ()
    in
    inner_handler request

let stop : unit Lwt_mvar.t = Lwt_mvar.create_empty ()

(* For more thorough protection, generate CSRF tokens with Dream.csrf_token, send them to the client (for instance, in <meta> tags of a single-page application), and require their presence in an X-CSRF-Token: header. *)
let main (config : Config.t) interface port single () =
  let single_middleware =
    if single then (* If single, we stop after the first request *)
      fun m req ->
      let* () = Lwt_mvar.put stop () in
      m req
    else Dream.no_middleware
  in
  Dream.initialize_log ~level:config.log_level ();
  try_libev ();
  Dream.run ?interface ?port ~adjust_terminal:false ~stop:(Lwt_mvar.take stop)
  @@ Dream.logger
  @@ (fun inner_handler request ->
       Dream.set_field request Config.field config;
       inner_handler request)
  @@ Dream.sql_pool (Config.database_uri config)
  @@ initialize_db_middleware @@ single_middleware
  @@ Dream.(
       router
         [
           get "/favicon.ico" @@ not_found;
           get "/static/**" @@ static "www/static";
           scope "/cache" [ Cache.middleware ]
             [ get "/**" @@ static (Fpath.to_string config.cache_folder) ];
           scope "/" [ sql_sessions ]
             [
               scope "/share" [] [ get "/:sharing_key" @@ Share.handler ];
               scope "/api" []
                 [
                   post "/comment/post" @@ Api.Comment.post ~config;
                   delete "/comment/delete/:comment_id" @@ Api.Comment.delete;
                   get "/comments/:item_key" @@ Api.Comment.list;
                 ];
               get "/comments/form/:item_key" @@ Views.Comments.show;
               get "/comments/form" @@ not_found;
               get "/comments/form/**" @@ not_found;
               get "/**" (fun req -> Views.Album.get_images_handler req);
             ];
         ])
