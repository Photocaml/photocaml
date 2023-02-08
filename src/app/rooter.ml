let routes = [ Dream.get "/**" (fun req -> Album_view.get_images_handler req) ]
