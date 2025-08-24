let gallery_container ?(noscript = true) images =
  let tag = if noscript then Tyxml.Html.noscript else Tyxml.Html.div in
  let open Tyxml.Html in
  tag
    ~a:
      [
        a_id "gallery";
        a_class [ "pswp-gallery"; "pswp-gallery--single-column" ];
      ]
    images

let data_attributes
    {
      Messages.Image.key;
      width;
      height;
      tileType;
      tileUrl;
      tileSize;
      tileOverlap;
      maxWidth;
      maxHeight;
      maxZoomWidth;
      thumbCropped;
      _;
    } =
  let orientation = if maxWidth > maxHeight then "horizontal" else "vertical" in
  let open Tyxml.Html in
  [
    a_user_data "img-key" key;
    a_user_data "orientation" orientation;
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
