let routes =
  [
    (* todo, use session cookies for keys *)
    Dream.get "/comments/form/:share_key/:item_key" @@ Comments_view.show;
    Dream.get "/comments/form" @@ Dream.not_found;
    Dream.get "/comments/form/**" @@ Dream.not_found;
    Dream.get "/**" (fun req -> Album_view.get_images_handler req);
  ]
