let cache_type str =
  if String.starts_with ~prefix:"thumb_" str then [ Data.Cache.Thumbnail ]
  else if String.starts_with ~prefix:"full_" str then [ Full; Tiles ]
  else []

let cache local_directory path =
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
    let source_path = Filename.concat Config.default.data_folder filepath in
    if Sys.file_exists source_path then fun request ->
      let* _ =
        let cache = cache_type last in
        Data.Process.image ~cache
        @@ Data.Image.make_source ~path:source_path Data.Image.Jpg
      in
      Dream.from_filesystem local_directory path request
    else Dream.not_found

let main () =
  Dream.run ~port:8000 @@ Dream.logger @@ Dream.router
  @@ List.concat
       [
         [
           Dream.get "/cache/**" @@ Dream.static ~loader:cache "cache";
           Dream.get "/static/**" @@ Dream.static "www/static";
           Dream.get "/photos/**" @@ Dream.static "data";
         ];
         App.Rooter.routes;
       ]
