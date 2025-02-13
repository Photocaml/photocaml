let log = Config.sub_log "photocaml.server.views.signin"

let login_form ~csrf_token =
  let open Tyxml.Html in
  form
    ~a:[ a_method `Post; a_action "/api/user/signin" ]
    [
      input
        ~a:[ a_input_type `Hidden; a_name "dream.csrf"; a_value csrf_token ]
        ();
      input
        ~a:[ a_input_type `Text; a_name "f_username"; a_placeholder "Username" ]
        ();
      input
        ~a:
          [
            a_input_type `Password;
            a_name "f_password";
            a_placeholder "Password";
          ]
        ();
      input ~a:[ a_input_type `Submit; a_value "Sign-in" ] ();
    ]

let html request =
  let csrf_token = Dream.csrf_token request in
  let session = Session.of_request request in
  let body_ =
    let open Tyxml.Html in
    if Session.user_is_signed_in session then
      [ txt "You are already signed in." ]
    else [ login_form ~csrf_token ]
  in
  let html =
    let open Tyxml.Html in
    html (head (title (txt "Sign-in")) []) (body body_)
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html
