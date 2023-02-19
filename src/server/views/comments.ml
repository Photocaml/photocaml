open Model

let write_form request =
  let open Tyxml.Html in
  let token = Dream.csrf_token request in
  form
    ~a:[ a_id "f_comment_post" ]
    [
      input ~a:[ a_name "dream.csrf"; a_input_type `Hidden; a_value token ] ();
      textarea ~a:[ a_id "f_body" ] (txt "content");
      input ~a:[ a_id "f_submit"; a_input_type `Button; a_value "Envoyer" ] ();
    ]

let html request item_key =
  let open Tyxml.Html in
  html
    (head
       (title (txt "Greeting"))
       [ link ~rel:[ `Stylesheet ] ~href:"/static/comments.css" () ])
    (* todo: maybe we should open a session for anonymous users to noy have to send the share key over and over again *)
    (body
       ~a:[ a_user_data "item-key" item_key ]
       [
         h1 [ txt "Good morning, " ];
         write_form request;
         script ~a:[ a_src "/static/comments.js" ] (txt "");
       ])

let html_to_string html = Format.asprintf "%a" (Tyxml.Html.pp ()) html
