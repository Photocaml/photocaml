open Common
module Log = (val Config.sub_log "photocaml.views.comment")

let placeholders =
  [|
    "Un commentaire vaut mieux que deux tu l'auras";
    "Je commente donc je suis";
    "C'est en commentant qu'on devient commentateur";
  |]

let rand_placeholder () =
  Random.int32 (Array.length placeholders |> Int32.of_int)
  |> Int32.to_int |> Array.get placeholders

let write_form ~csrf_token ~user =
  let open Tyxml.Html in
  let username = Model.User.username user in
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
                  a_required ();
                ]
              ();
          ];
      ]
  in
  let username_input =
    div
      ~a:[ a_class [ "control"; "has-icons-left"; "is-expanded" ] ]
      [
        (let a =
           let common =
             [
               a_class [ "input" ];
               a_id "f_username";
               a_name "f_username";
               a_input_type `Text;
               a_placeholder "Pseudonyme";
               a_value username;
               a_required ();
               a_pattern Model.Account.valid_username_regex;
             ]
           in
           if Model.User.is_anonymous user then common
           else a_readonly () :: common
         in
         input ~a ());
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
              a_input_type `Submit;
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
      input
        ~a:[ a_name "dream.csrf"; a_input_type `Hidden; a_value csrf_token ]
        ();
      textarea;
      control_group;
    ]

let comment_template =
  Fragment.comment { Messages.Comment.dummy with editor = true }

let alert_template =
  let open Tyxml.Html in
  div
    ~a:[ a_class [ "message"; "is-danger" ] ]
    [ div ~a:[ a_class [ "alert-body"; "message-body" ] ] [] ]

(* The comments are rendered in an iframe *)
let html context user item_key =
  let csrf_token = Csrf.get_token context in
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
                 write_form ~csrf_token ~user;
                 div ~a:[ a_class [ "block" ]; a_id "alerts" ] [];
                 div ~a:[ a_id "comments"; a_class [ "block" ] ] [];
               ];
           ];
         template ~a:[ a_id "t_alert" ] [ alert_template ];
         template ~a:[ a_id "t_comment" ] [ comment_template ];
         script ~a:[ a_src "/static/comments.js" ] (txt "");
         script ~a:[ a_src "/static/comments_view_js.bc.js" ] (txt "");
       ])

let show ~item_key context request _cfg =
  Log.debug (fun log -> log "Item key is %S" item_key);
  match Uuidm.of_string item_key with
  | None -> Vivif.empty_response `Bad_request
  | Some uuid ->
      Model.Image.with_item context uuid
        ~default:(Vivif.empty_response `Not_found)
      @@ fun item ->
      Session.handle_with_authorized_user_exn context request
        (Image (item, `Comment))
      @@ fun (User u) ->
      let open Vif.Response.Syntax in
      let* () = Vif.Response.with_tyxml request @@ html context u.id item_key in
      Vif.Response.respond `OK
