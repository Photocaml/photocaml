open Lwt.Syntax
open Data

let get_images (req : Dream.request) =
  let path = Dream.(from_path @@ target req) in
  let path_in_data =
    Filename.concat Config.default.data_folder
    @@ String.concat ~sep:Filename.dir_sep path
  in
  try
    let* images = Scanner.full_scan ~folder:path_in_data () in
    let images =
      List.sort
        ~cmp:(fun i1 i2 -> String.compare i1.Image.source.path i2.source.path)
        images
    in
    Dream.html (Templates.App.body images)
  with Not_found -> Dream.not_found req
