let image_to_html
    {
      Messages.Image.key;
      src;
      width;
      height;
      msrc;
      tileType;
      tileUrl;
      tileSize;
      tileOverlap;
      maxWidth;
      maxHeight;
      maxZoomWidth;
      thumbCropped;
      comment_count;
    } =
  let open Tyxml.Html in
  let direction = if maxWidth > maxHeight then "horizontal" else "vertical" in
  let item_direction = Format.sprintf "item-%s" direction in
  let thumb_direction = Format.sprintf "item-%s" direction in
  let data_attributes =
    [
      a_user_data "img-key" key;
      a_user_data "cropped" thumbCropped;
      a_user_data "pswp-width" @@ string_of_int width;
      a_user_data "pswp-height" @@ string_of_int height;
      a_user_data "pswp-max-width" @@ string_of_int maxWidth;
      a_user_data "pswp-max-height" @@ string_of_int maxHeight;
      a_user_data "pswp-tile-type" tileType;
      a_user_data "pswp-tile-url" tileUrl;
      a_user_data "pswp-tile-size" @@ string_of_int tileSize;
      a_user_data "pswp-tile-overlap" @@ string_of_int tileOverlap;
      a_user_data "pswp-max-zoom-width" @@ string_of_int maxZoomWidth;
    ]
  in
  let badge =
    if comment_count > 0 then
      [
        span
          ~a:[ a_class [ "comment-count"; "tag"; "is-white" ] ]
          [ txt @@ string_of_int comment_count ];
      ]
    else []
  in
  a
    ~a:
      (a_class [ "pswp-gallery__item"; "item"; item_direction ]
      :: a_href src :: a_target "_blank" :: data_attributes)
    (* todo: loading="lazy" ! *)
    (img
       ~a:[ a_class [ "thumb"; thumb_direction ] ]
       ~src:msrc ~alt:"Thumbnail" ()
    :: badge)
