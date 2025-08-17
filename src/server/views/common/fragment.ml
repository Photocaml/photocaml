let icon ~name ?(alt = name) size =
  let open Tyxml.Html in
  let src = Format.sprintf "/static/icons/%s.svg" name in
  span ~a:[ a_class [ "icon" ] ] [ img ~src ~alt ~a:[ a_width size ] () ]

let panel ~title ?(c = []) ?(a = []) l =
  let a' = a in
  let title_ = title in
  let open Tyxml.Html in
  let heading = p ~a:[ a_class [ "panel-heading" ] ] [ txt title_ ] in
  Tag.panel ~c ~a:a'
    [ heading; div ~a:[ a_class [ "panel-block"; "panel-content" ] ] l ]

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

let gallery_item ({ Messages.Image.key; src; msrc; comment_count; _ } as item) =
  let open Tyxml.Html in
  let badge =
    let c = if comment_count > 0 then [ "visible" ] else [] in
    div
      ~a:
        [
          a_class
            ("action-button" :: "tag" :: "is-white" :: "is-medium"
           :: "is-rounded" :: "is-hoverable" :: c);
        ]
      [
        a
          ~a:[ a_user_data "link-type" "item"; a_user_data "item-key" key ]
          [ txt @@ "💬 " ^ string_of_int comment_count ];
      ]
  in
  let download =
    let full_filename =
      let max_size = string_of_int (max item.width item.height) in
      String.concat ~sep:"."
      @@
      match List.rev (String.split_on_char ~by:'.' item.filename) with
      | ext :: name -> List.rev_append name [ max_size; ext ]
      | name -> List.rev_append name [ max_size ]
    in
    [
      div
        ~a:
          [
            a_class
              [
                "action-button";
                "tag";
                "is-white";
                "is-medium";
                "is-rounded";
                "is-hoverable";
              ];
          ]
        [
          a
            ~a:
              [
                a_href src;
                a_download (Some full_filename);
                a_onclick "event.stopPropagation();";
                a_title "Télécharger l'image";
              ]
            [ txt @@ "💾" ];
        ];
      div
        ~a:
          [
            a_class
              [
                "action-button";
                "tag";
                "is-white";
                "is-medium";
                "is-rounded";
                "is-hoverable";
              ];
          ]
        [
          a
            ~a:
              [
                a_href item.original_src;
                a_download (Some item.filename);
                a_onclick "event.stopPropagation();";
                a_title "Télécharger l'image originale";
              ]
            [ txt @@ "💾 ⭐️" ];
        ];
    ]
  in
  let overlay =
    div
      ~a:[ a_class [ "item-overlay" ] ]
      [
        div ~a:[ a_class [ "item-overlay-row" ] ] download;
        div ~a:[ a_class [ "item-overlay-row" ] ] [ badge ];
      ]
  in
  let data_attributes = Gallery_utils.data_attributes item in
  div
    ~a:
      [
        a_class [ "pswp-gallery__item"; "item"; "is-clickable" ];
        a_user_data "img-key" key;
      ]
    [
      a
        ~a:
          (a_id (Format.sprintf "thumb-%s" key)
          :: a_href src :: a_target "_blank" :: data_attributes)
        [
          img
            ~a:[ a_class [ "thumb" ]; a_loading `Lazy ]
            ~src:msrc ~alt:item.filename ();
        ];
      overlay;
    ]
