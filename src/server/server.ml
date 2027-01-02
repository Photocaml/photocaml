open Vif
module Log = (val Config.sub_log "photocaml.server_main")

(* Todo: For more thorough protection, generate CSRF tokens with Dream.csrf_token, send them to the client (for instance, in <meta> tags of a single-page application), and require their presence in an X-CSRF-Token: header. *)
let main cli_options interface port _no_tls base_url () =
  Miou_unix.run @@ fun () ->
  Config.with_rng cli_options @@ fun config ->
  Caqti_miou.Switch.run @@ fun switch ->
  let () = Log.app (fun m -> m "Starting Photocaml") in
  let config =
    Option.map_or ~default:config
      (fun base_url -> { config with Config.base_url })
      base_url
  in
  (* let handle = Api.Endpoints.handle config in *)
  (* let maybe_set_secret =
    Option.map_or ~default:Dream.no_middleware
      (fun s -> Dream.set_secret s)
      config.secret
  in *)
  let caqti =
    let finally pool = Caqti_miou_unix.Pool.drain pool in
    Vif.Device.v ~name:"caqti" ~finally [] @@ fun sw ->
    let pool = Db.connect_pool config sw in
    let _ = Caqti_miou_unix.Pool.use (Db.init config) pool in
    pool
  in
  let with_context f req server cfg =
    let sql_pool = Vif.Server.device caqti server in
    Result.get_lazy (fun _ ->
        (* TODO SECURITY LOG *) Vivif.empty_response `Internal_server_error)
    @@ Context.wrap_sql sql_pool (fun db ->
        Log.debug (fun m -> m "R: %s" (Request.target req));
        Session.with_session config req server db @@ fun session ->
        let context = Context.make config server sql_pool session in
        f context req cfg)
  in
  let default _context req _cfg =
    let open Vif.Response.Syntax in
    let field = "content-type" in
    let* () = Vif.Response.add ~field "text/html; charset=utf-8" in
    let* () = Vif.Response.with_text req "POUET" in
    Vif.Response.respond `OK
  in
  let routes =
    let open Vif.Uri in
    let open Vif.Route in
    let api =
      let open Api in
      let base = rel / "api" in
      [
        post (Type.m User.sign_in_form) (base / "user" / "signin" /?? nil)
        --> with_context User.sign_in;
      ]
      (* get "/comments/form/:item_key" Views.Comments.show; *)
    in
    let comments =
      let base = rel / "comments" in
      [
        ( get (base / "form" /% string `Path /?? any) --> fun req item_key ->
          with_context (Views.Comments.show ~item_key) req );
      ]
    in
    let shares =
      let base = rel / "share" in
      [
        ( get (base /% string `Path /?? any) --> fun req share_key ->
          with_context (Share.handler ~share_key ~item_key:None) req );
      ]
    in
    [ get (rel /?? nil) --> with_context default ] @ shares @ comments @ api
  in
  let cfg =
    let domains = Domain.recommended_domain_count () in
    let sockaddr =
      let interface =
        Option.fold
          (fun _ -> Unix.inet_addr_of_string)
          Unix.inet_addr_loopback interface
      in
      Unix.(ADDR_INET (interface, port))
    in
    Vif.config ~domains sockaddr
  in
  let devices = Vif.Devices.[ caqti ] in
  let middlewares = Middlewares.[ Session.middleware; Csrf.middleware ] in
  Vif.run ~cfg ~devices ~middlewares routes switch
(* Dream.run ?interface ?port ~stop ~tls:(not no_tls)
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
         ]) *)
