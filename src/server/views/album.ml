open Lwt.Syntax
open Model
module Cache = Files.Cache

let log = Dream.sub_log "photocaml.album_view"

(** Prepare the image for the client side *)
let prepare_image ~config (image : Image.t) =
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
    Format.sprintf "%a/{z}/{x}_{y}.jpg" Fpath.pp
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
      thumbCropped = "true";
    }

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
      a_user_data "pswp-tile-max-zoom-width" @@ string_of_int maxZoomWidth;
    ]
  in
  a
    ~a:
      (a_class [ "pswp-gallery__item"; "item"; item_direction ]
      :: a_href src :: a_target "_blank" :: data_attributes)
    [
      (* todo: loading="lazy" ! *)
      img
        ~a:[ a_class [ "thumb"; thumb_direction ] ]
        ~src:msrc ~alt:"Thumbnail" ();
    ]

let gallery images =
  let open Tyxml.Html in
  section
    ~a:[ a_class [ "section" ] ]
    [
      div
        ~a:
          [
            a_id "gallery";
            a_class [ "pswp-gallery"; "pswp-gallery--single-column" ];
          ]
        images;
    ]

let sidebar =
  let open Tyxml.Html in
  div
    ~a:
      [
        a_id "sidebar";
        a_class [ "fixed"; "top-0"; "bottom-0"; "right-0"; "w5-l"; "bg-white" ];
      ]
    [
      iframe ~a:[ a_id "comments_frame"; a_style "width:100%; height:100%;" ] [];
    ]

let sort_button = Components.Icons_dropdown.view Components_defs.sort_select

let html ~share_key ~config ~title images =
  let images =
    List.map images ~f:(fun i -> prepare_image ~config i |> image_to_html)
  in
  let additional_menu_items =
    let open Tyxml.Html in
    [
      div
        ~a:[ a_class [ "navbar-item" ] ]
        [
          button
            ~a:[ a_id "share_btn"; a_class [ "button"; "is-primary" ] ]
            [ strong [ txt "Partager" ] ];
        ];
      div ~a:[ a_class [ "navbar-item" ] ] [ sort_button ];
    ]
  in
  let body_data = [ ("share-key", share_key) ] in
  let html =
    let photoswipe_container = Tyxml.Html.(div ~a:[ a_id "photoswipe" ] []) in
    Layout_main.make ~css:"_album.css"
      ~js:[ "_album.js"; "album_js.bc.js" ]
      ~title ~additional_menu_items ~body_data
      [ sidebar; gallery images; photoswipe_container ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html

let show_images ~title ~(context : Config.Context.t) request images =
  let images =
    List.sort
      ~cmp:(fun i1 i2 -> Fpath.compare i1.Image.source.path i2.source.path)
      images
  in
  let share_key = Option.value ~default:"" context.share_key in
  Dream.html @@ html ~config:context.config ~share_key ~title images
