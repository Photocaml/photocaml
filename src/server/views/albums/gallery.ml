open Model
module Cache = Files.Cache

(** Prepare the image for the client side *)
let prepare_image ~comment_count ~config (image : Image.t) =
  let uuid = Uuidm.to_string image.uuid in
  let src = Route.item uuid "full" in
  let msrc = Route.item uuid "thumb" in
  let original_src = Route.item uuid "original" in
  (* todo, this is ugly *)
  let width = fst @@ Cache.full_size ~config image in
  let height = snd @@ Cache.full_size ~config image in
  let maxWidth = fst @@ Image.size image in
  let maxHeight = snd @@ Image.size image in
  let maxZoomWidth = int_of_float (float_of_int maxWidth *. 4.) in
  let tileUrl = Format.sprintf "%s/{x}/{y}/{z}" @@ Route.item uuid "tiles" in
  let key = Uuidm.to_string image.uuid in
  let filename = image.source.filename in
  Messages.Image.
    {
      key;
      src;
      original_src;
      filename;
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
      thumbCropped = "true";
      comment_count;
    }
