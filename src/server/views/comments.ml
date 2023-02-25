open Model

let write_form request =
  let open Tyxml.Html in
  let token = Dream.csrf_token request in
  let textarea =
    div
      ~a:[ a_class [ "field" ] ]
      [
        label ~a:[ a_class [ "label" ] ] [ txt "Commentaire" ];
        div
          ~a:[ a_class [ "control" ] ]
          [ textarea ~a:[ a_id "f_body"; a_name "f_body" ] (txt "") ];
      ]
  in
  let control_group =
    div
      ~a:[ a_class [ "field"; "is-grouped" ] ]
      [
        div
          ~a:[ a_class [ "control" ] ]
          [
            input
              ~a:
                [
                  a_id "f_submit";
                  a_input_type `Button;
                  a_class [ "button"; "is-link" ];
                  a_value "Envoyer";
                ]
              ();
          ];
      ]
  in
  form
    ~a:[ a_id "f_comment_post" ]
    [
      input ~a:[ a_name "dream.csrf"; a_input_type `Hidden; a_value token ] ();
      textarea;
      control_group;
    ]

let html request item_key =
  let open Tyxml.Html in
  html
    (head
       (title (txt "Greeting"))
       [ link ~rel:[ `Stylesheet ] ~href:"/static/comments.css" () ])
    (body
       ~a:[ a_user_data "item-key" item_key ]
       [
         section
           ~a:[ a_class [ "section" ] ]
           [
             (* div ~a:[a_class ["hero"]] p ~a:[a_class []] [txt "Commentaires"]; *)
             div ~a:[ a_class [ "" ] ] [ write_form request ];
           ];
         script ~a:[ a_src "/static/comments.js" ] (txt "");
       ])

let html_to_string html = Format.asprintf "%a" (Tyxml.Html.pp ()) html
