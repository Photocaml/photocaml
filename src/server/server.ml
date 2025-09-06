open Import
open Lwt.Syntax

let log = Config.sub_log "photocaml.server_main"

let initialize_db_middleware config =
  let initialized = ref false in
  fun (inner_handler : Dream.handler) request ->
    let%lwt () =
      if not !initialized then (
        initialized := true;
        Dream.sql request (Db.init config))
      else Lwt.return ()
    in
    inner_handler request

let stop : unit Lwt_mvar.t = Lwt_mvar.create_empty ()

(* Todo: For more thorough protection, generate CSRF tokens with Dream.csrf_token, send them to the client (for instance, in <meta> tags of a single-page application), and require their presence in an X-CSRF-Token: header. *)
let main (config : Config.t) interface port no_tls base_url single () =
  Utils.try_libev log ();
  let single_middleware =
    if single then (* If single, we stop after the first request *)
      fun m req ->
      let* response = m req in
      let+ () =
        log.info (fun log ->
            log "Single mode, shutting down after the first request.");
        Lwt_mvar.put stop ()
      in
      response
    else Dream.no_middleware
  in
  let config =
    Option.map_or ~default:config
      (fun base_url -> { config with base_url })
      base_url
  in
  let () =
    let open Sys in
    [ sigint; sigterm ]
    |> List.iter ~f:(fun s ->
           set_signal s
             (Signal_handle (fun _ -> ignore @@ Lwt_mvar.put stop ())))
  in
  let stop =
    let* () = Lwt_mvar.take stop in
    log.info (fun l ->
        l "Waiting for tasks to finish before exiting. (%i remaining)"
          (Hashtbl.length Files.Process_queue.current));
    let+ () = Files.Process_queue.wait_for_current () in

    log.info (fun l -> l "All tasks finished.");
    flush_all ()
  in
  let handle = Api.Endpoints.handle config in
  let maybe_set_secret =
    Option.map_or ~default:Dream.no_middleware
      (fun s -> Dream.set_secret s)
      config.secret
  in
  Dream.run ?interface ?port ~stop ~tls:(not no_tls)
  @@ Dream.logger @@ Dream_encoding.compress @@ maybe_set_secret
  @@ Dream.sql_pool (Config.database_uri config)
  @@ initialize_db_middleware config
  @@ single_middleware
  @@ Dream.origin_referrer_check
     (* TODO SECURITY is this enough to protect the websockets from common CSRF attacks ? *)
  @@ Dream.(
       router
         [
           get "/favicon.ico" not_found;
           get "/static/push_service.bc.js" (fun req ->
               let open Lwt.Syntax in
               let+ res =
                 from_filesystem "www/static" "push_service.bc.js" req
               in
               Dream.add_header res "Service-Worker-Allowed" "/";
               res);
           get "/static/**" @@ static "www/static";
           scope "/" [ sql_sessions ]
             [
               scope "/store" []
                 [
                   get "/:item_key/:size" @@ Files.Store.handle ~config;
                   get "/:item_key/tiles/:x/:y/:z"
                   @@ Files.Store.handle_tile ~config;
                 ];
               scope "/share" []
                 [
                   get "" Views.Home.html;
                   get "/" Views.Home.html;
                   get "/:sharing_key" @@ Share.handler ~config;
                   get "/:share_key/:item_uuid/full" @@ Share.handler_og config;
                   get "/:sharing_key/:item_key" @@ Share.handler ~config;
                 ];
               scope "/album" []
                 [
                   get "/create" Albums.Create.html;
                   get "/:album_uuid" @@ Album.show config;
                   get "/:album_uuid/add"
                   @@ Album.add_images_form ~config ~offset:0
                        ~already_selected_images:[];
                   post "/:album_uuid/add" @@ Album.add_images ~config;
                   post "/:album_uuid/add/:offset"
                   @@ Album.add_images_form_next ~config;
                   get "/:album_uuid/upload" @@ Album.upload_image ~config;
                   post "/:album_uuid/share" @@ Album.new_share ~config;
                   get "/:album_uuid/:item_key" @@ Album.show config;
                 ];
               scope "/api" []
                 [
                   (* TODO this is starting to be a mess. We should normalize
                      the routes and group them in sub-scopes at some point.
                      Maybe if we migrate to vif one day ? *)
                   get "/token" @@ Api.Common.get_token ~config;
                   get "/app-server-key" @@ Api.Push.get_key config;
                   post "/user/new" @@ Api.User.signup ~config;
                   post "/user/signin" @@ Api.User.sign_in ~config;
                   get "/user/signout" @@ Api.User.sign_out ~config;
                   post "/album/create" @@ Api.Album.create ~config;
                   post "/album/:album_uuid/upload"
                   @@ Album.upload_image_api ~config;
                   post "/device-upload" @@ Device.upload ~config;
                   post "/comment/post" @@ Api.Comment.post ~config;
                   delete "/comment/delete/:comment_uuid" Api.Comment.delete;
                   get "/album/:album_key/comments" Api.Comment.of_album;
                   get "/album/:album_key/live-comments"
                     Api.Comment.of_album_live;
                   put "/album/:album_key/item/:item_uuid/reaction"
                   @@ Api.Comment.react_from_album config;
                   get "/share/:share_key/comments" Api.Comment.of_share;
                   get "/share/:share_key/live-comments"
                     Api.Comment.of_share_live;
                   put "/share/:share_key/item/:item_uuid/reaction"
                   @@ Api.Comment.react_from_share config;
                 ];
               handle Api.Endpoints.Album.update;
               get "/comments/form/:item_key" Views.Comments.show;
               (* TODO: we should use the api for that *)
               get "/comments/form" not_found;
               get "/comments/form/**" not_found;
               get "/signin" Signin.html;
               get "/" Views.Home.html;
             ];
         ])
