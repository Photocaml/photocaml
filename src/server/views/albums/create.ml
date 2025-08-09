let route = "/album/create"

let form request =
  let csrf_token = Dream.csrf_token request in
  let open Tyxml.Html in
  form
    ~a:[ a_method `Post; a_action "/api/album/create" ]
    [
      input
        ~a:[ a_input_type `Hidden; a_name "dream.csrf"; a_value csrf_token ]
        ();
      input
        ~a:
          [
            a_input_type `Text;
            a_name "f_album_name";
            a_placeholder "Album name";
          ]
        ();
      input ~a:[ a_input_type `Submit; a_value "Create album" ] ();
    ]

let html request =
  Session.handle_with_authorized_user_exn request (Model.Rights.Albums `Edit)
  @@ fun (Registered_user user) ->
  let open Lwt.Syntax in
  let* html =
    Layouts.Main.make request (Registered user) ~css:"_home.css"
      ~title:"Accueil"
      [ form request ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html
