open Lwt.Syntax
open Model

let get_images db ~(config : Config.t) path =
  let path_in_data =
    Filename.concat config.data_folder
    @@ String.concat ~sep:Filename.dir_sep path
  in
  let* images =
  Files.Scanner.full_scan db ~config ~folder:path_in_data () in
  let images =
    List.sort
      ~cmp:(fun i1 i2 -> String.compare i1.Image.source.path i2.source.path)
      images
  in
  Dream.html (Templates.App.body ~config images)

let get_images_handler (req : Dream.request) =
  (* TODO move ouside of dream *)
  let config = Config.from_req req in

  let path = Dream.(from_path @@ target req) in
  try
  Dream.sql req (fun db ->
  get_images db ~config path) with Not_found -> Dream.not_found req
