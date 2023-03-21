open Lwt.Syntax
open Model

let log = Dream.sub_log "photocaml.album_view"

let show_images ~title ~context request images =
  let images =
    List.sort
      ~cmp:(fun i1 i2 -> Fpath.compare i1.Image.source.path i2.source.path)
      images
  in
  Dream.html (Templates.App.body ~title ~context request images)
