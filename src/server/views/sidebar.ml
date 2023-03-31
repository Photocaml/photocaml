open Common.Html_utils

let alert_template =
  let open Tyxml.Html in
  div
    ~a:[ a_class [ "message"; "is-danger" ] ]
    [ div ~a:[ a_class [ "alert-body"; "message-body" ] ] [] ]

let tabs =
  let open Tyxml.Html in
  let item ~name ~alt ?(active = false) () =
    let classes = if not active then [] else [ "is-active" ] in
    li ~a:[ a_class classes ] [ a [ Fragment.icon ~name ~alt 32 ] ]
  in

  div
    ~a:[ a_class [ "tabs"; "is-centered"; "is-large" ] ]
    [
      ul
        [
          item ~name:"information-outline" ~alt:"Onglet informations" ();
          item ~name:"comment-text" ~alt:"Onglet commentaires" ~active:true ();
          item ~name:"face-man-shimmer" ~alt:"Onglet retouches" ();
        ];
    ]

let html ~csrf_token ~username =
  let open Tyxml.Html in
  Tag.section
    ~c:[ "fixed"; "top-0"; "bottom-0"; "right-0"; "w5-l"; "bg-white" ]
    ~a:[ a_id "sidebar" ]
    [
      Tag.box
        ~c:[ "is-flex"; "is-flex-direction-column" ]
        [
          tabs;
          div
            ~a:[ a_class [ "is-flex-grow-1" ]; a_style "overflow-y: auto;" ]
            [
              Tag.block [ Comments.write_form ~csrf_token ~username ];
              div ~a:[ a_class [ "block" ]; a_id "alerts" ] [];
              div ~a:[ a_id "item_comments_container" ] [];
              template ~a:[ a_id "t_alert" ] [ alert_template ];
            ];
        ];
    ]
