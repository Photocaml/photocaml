open Lwt.Syntax
open Model
module Cache = Files.Cache

let log = Dream.sub_log "photocaml.album_view"

let message_of_image ~config (image : Image.t) =
  let root = Fpath.v "/cache" in
  let src = Cache.full_for ~root ~config image |> Fpath.to_string in
  let msrc = Cache.thumbnail_for ~root ~config image |> Fpath.to_string in
  (* todo, this is ugly *)
  let width = fst @@ Cache.full_size ~config image in
  let height = snd @@ Cache.full_size ~config image in
  let maxWidth = fst @@ Image.size image in
  let maxHeight = snd @@ Image.size image in
  let maxZoomWidth = int_of_float (float_of_int maxWidth *. 4.) in
  let tileUrl =
    Format.sprintf "%a/{z}/{x}_{y}" Fpath.pp
    @@ Cache.tiles_for ~root ~config image
  in
  Messages.Image.
    {
      key = image.key;
      src;
      width;
      height;
      msrc;
      tileType = "deepzoom";
      tileUrl;
      tileSize = 254;
      tileOverlap = 1;
      maxWidth;
      maxHeight;
      maxZoomWidth;
      cropped = "true";
    }

let show_images ~title ~(context : Config.Context.t) request images =
  let images =
    List.sort
      ~cmp:(fun i1 i2 -> Fpath.compare i1.Image.source.path i2.source.path)
      images
  in

  let images_json =
    images
    |> List.map ~f:(message_of_image ~config:context.config)
    |> Messages.Image.encode_multi
  in
  Dream.html (Templates.App.body ~title ~images_json ~context request images)
