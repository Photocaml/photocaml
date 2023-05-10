module Tag = struct
  open Tyxml.Html

  let with_classes base_classes ?(classes = [])
      ?(a : [< Html_types.common ] attrib list_wrap = []) () =
    a_class (List.rev_append base_classes classes) :: a

  let div_with_classes base_classes ?(classes = [])
      ?(a : [< Html_types.common ] attrib list_wrap = []) =
    let a = a_class (List.rev_append base_classes classes) :: a in
    div ~a

  let block ?c ?a l = div_with_classes [ "block" ] ?classes:c ?a l
  let box ?c ?a l = div_with_classes [ "box" ] ?classes:c ?a l
  let columns ?c ?a l = div_with_classes [ "columns" ] ?classes:c ?a l
  let column ?c ?a l = div_with_classes [ "column" ] ?classes:c ?a l
  let panel ?c ?a l = div_with_classes [ "panel" ] ?classes:c ?a l

  let section ?c ?a l =
    let a = with_classes [ "section" ] ?classes:c ?a () in
    section ~a l

  module Meta = struct
    let og ~name content =
      let property = Format.sprintf "og:%s" name in
      meta ~a:[ a_property property; a_content content ] ()

    let og_image ~src ~height ~width =
      [
        og ~name:"image" src;
        og ~name:"image:width" (string_of_int width);
        og ~name:"image:height" (string_of_int height);
      ]
  end
end

module Fragment = struct
  let icon ~name ?(alt = name) size =
    let open Tyxml.Html in
    let src = Format.sprintf "/static/icons/%s.svg" name in
    span ~a:[ a_class [ "icon" ] ] [ img ~src ~alt ~a:[ a_width size ] () ]

  let panel ~title ?c ?a l =
    let title_ = title in
    let open Tyxml.Html in
    let heading = p ~a:[ a_class [ "panel-heading" ] ] [ txt title_ ] in
    Tag.panel (heading :: l)

  let comment ~media_left { Messages.Comment.id; text; username; editor; _ } =
    let open Tyxml.Html in
    let delete =
      if not editor then []
      else
        [
          div
            ~a:[ a_class [ "media-right" ] ]
            [
              button
                ~a:
                  [
                    a_class [ "delete" ];
                    a_user_data "delete-id" (string_of_int id);
                  ]
                [];
            ];
        ]
    in
    div
      ~a:[ a_class [ "box" ] ]
      [
        article
          ~a:[ a_class [ "media" ] ]
          (media_left
          :: div
               ~a:[ a_class [ "media-content" ] ]
               [
                 p [ strong ~a:[ a_class [ "username" ] ] [ txt username ] ];
                 p ~a:[ a_class [ "comment_text" ] ] [ txt text ];
               ]
          :: delete);
      ]

  let comment_with_thumbnail ~key ~src =
    let media_left =
      let open Tyxml.Html in
      let anchor = Format.sprintf "#%s" key in
      div
        ~a:[ a_class [ "media-left" ] ]
        [
          a
            ~a:
              [
                a_href anchor;
                a_user_data "link-type" "item";
                a_user_data "item-key" key;
              ]
            [
              img ~src ~alt:""
                ~a:[ a_class [ "image"; "is-64x64"; "thumb-cropped" ] ]
                ();
            ];
        ]
    in
    comment ~media_left

  let comment =
    let media_left =
      let open Tyxml.Html in
      div
        ~a:[ a_class [ "media-left" ] ]
        [
          img ~src:"/static/icons/incognito-circle.svg" ~alt:""
            ~a:[ a_class [ "image"; "is-32x32" ] ]
            ();
        ]
    in
    comment ~media_left

  let gallery_item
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
        (a_id (Format.sprintf "thumb-%s" key)
        :: a_class [ "pswp-gallery__item"; "item"; item_direction ]
        :: a_href src :: a_target "_blank" :: data_attributes)
      (* todo: loading="lazy" ! *)
      (img
         ~a:[ a_class [ "thumb"; thumb_direction ] ]
         ~src:msrc ~alt:"Thumbnail" ()
      :: badge)

  let make_images_lazy str =
    String.replace ~which:`All ~sub:"alt=" ~by:"loading=\"lazy\" alt=" str
end
