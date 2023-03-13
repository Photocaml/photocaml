(* open Model *)
let log = Dream.sub_log "photocaml.views.comment"

let placeholders =
  [|
    "Un commentaire vaut mieux que deux tu l'auras";
    "Je commente donc je suis";
    "C'est en commentant qu'on devient commentateur";
  |]

let rand_placeholder () =
  Random.int32 (Array.length placeholders |> Int32.of_int)
  |> Int32.to_int |> Array.get placeholders

let write_form request =
  let open Tyxml.Html in
  let token = Dream.csrf_token request in
  let username =
    Option.value ~default:"" @@ Session.(get_username @@ of_request request)
  in
  let textarea =
    div
      ~a:[ a_class [ "field" ] ]
      [
        div
          ~a:[ a_class [ "control" ] ]
          [
            input
              ~a:
                [
                  a_class [ "input" ];
                  a_id "f_body";
                  a_name "f_body";
                  a_placeholder @@ rand_placeholder ();
                ]
              ();
          ];
      ]
  in
  let username_input =
    div
      ~a:[ a_class [ "control"; "has-icons-left"; "is-expanded" ] ]
      [
        input
          ~a:
            [
              a_class [ "input" ];
              a_id "f_username";
              a_name "f_username";
              a_input_type `Text;
              a_placeholder "Pseudonyme";
              a_value username;
            ]
          ();
        span
          ~a:[ a_class [ "icon"; "is-small"; "is-left" ] ]
          [
            img
              ~a:[ a_style "width:1.5rem;" ]
              ~src:"/static/icons/incognito.svg" ~alt:"Username field" ();
          ];
      ]
  in
  let submit_btn =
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
      ]
  in
  let control_group =
    div ~a:[ a_class [ "field"; "is-grouped" ] ] [ username_input; submit_btn ]
  in
  form
    ~a:[ a_class [ "block" ]; a_id "f_comment_post" ]
    [
      input ~a:[ a_name "dream.csrf"; a_input_type `Hidden; a_value token ] ();
      textarea;
      control_group;
    ]

let comment_template =
  let open Tyxml.Html in
  div
    ~a:[ a_class [ "box" ] ]
    [
      article
        ~a:[ a_class [ "media" ] ]
        [
          div
            ~a:[ a_class [ "media-left" ] ]
            [
              img ~src:"/static/icons/incognito-circle.svg" ~alt:""
                ~a:[ a_class [ "image"; "is-32x32" ] ]
                ();
            ];
          div
            ~a:[ a_class [ "media-content" ] ]
            [
              p [ strong ~a:[ a_class [ "username" ] ] [ txt "pouetholder" ] ];
              p ~a:[ a_class [ "comment_text" ] ] [ txt "pouetholder" ];
            ];
          div
            ~a:[ a_class [ "media-right" ] ]
            [ button ~a:[ a_class [ "delete" ] ] [] ];
        ];
    ]

let alert_template =
  let open Tyxml.Html in
  div
    ~a:[ a_class [ "message"; "is-danger" ] ]
    [ div ~a:[ a_class [ "alert-body"; "message-body" ] ] [] ]

let html request item_key =
  let open Tyxml.Html in
  html
    (head
       (title (txt "Commentaires"))
       [
         meta
           ~a:
             [
               a_name "viewport";
               a_content "width=device-width, initial-scale=1";
             ]
           ();
         link ~rel:[ `Stylesheet ] ~href:"/static/comments.css" ();
       ])
    (body
       ~a:[ a_user_data "item-key" item_key ]
       [
         main
           [
             section
               ~a:[ a_class [ "hero"; "is-small"; "is-primary" ] ]
               [
                 div
                   ~a:[ a_class [ "hero-body" ] ]
                   [ p ~a:[ a_class [ "title" ] ] [ txt "Commentaires" ] ];
               ];
             section
               ~a:[ a_class [ "section" ] ]
               [
                 write_form request;
                 div ~a:[ a_class [ "block" ]; a_id "alerts" ] [];
                 div ~a:[ a_id "comments"; a_class [ "block" ] ] [];
               ];
           ];
         template ~a:[ a_id "t_alert" ] [ alert_template ];
         template ~a:[ a_id "t_comment" ] [ comment_template ];
         script ~a:[ a_src "/static/comments.js" ] (txt "");
         script ~a:[ a_src "/static/comments_view_js.bc.js" ] (txt "");
       ])

let html_to_string html = Format.asprintf "%a" (Tyxml.Html.pp ()) html

let show request =
  let item_key = Dream.param request "item_key" in
  log.debug (fun log -> log "Item key is %S" item_key);
  match%lwt Api.Comment.authorized request ~item_key with
  | Ok true -> Dream.html @@ html_to_string @@ html request item_key
  | Ok false -> Dream.empty `Unauthorized
  | Error (#Caqti_error.call_or_retrieve as err) -> raise @@ Caqti_error.Exn err
  | Error _ -> Dream.empty `Internal_Server_Error
