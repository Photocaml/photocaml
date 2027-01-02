let route = "/album/create"

let form context =
  let csrf_token = Csrf.get_token context in
  let open Tyxml.Html in
  form
    ~a:[ a_method `Post; a_action "/api/album/create" ]
    [
      input
        ~a:[ a_input_type `Hidden; a_name "dream.csrf"; a_value csrf_token ]
        ();
      div
        ~a:[ a_class [ "field"; "is-grouped" ] ]
        [
          div
            ~a:[ a_class [ "control" ] ]
            [
              input
                ~a:
                  [
                    a_class [ "input" ];
                    a_input_type `Text;
                    a_name "f_album_name";
                    a_placeholder "Album name";
                  ]
                ();
            ];
          div
            ~a:[ a_class [ "control" ] ]
            [
              input
                ~a:
                  [
                    a_class [ "button"; "is-primary" ];
                    a_input_type `Submit;
                    a_value "Create album";
                  ]
                ();
            ];
        ];
    ]

let html context request =
  Session.handle_with_authorized_user_exn context request
    (Model.Rights.Albums `Edit)
  @@ fun (Registered_user user) ->
  let html =
    Layouts.Main.make context (Registered user) ~css:"_home.css"
      ~title:"Accueil"
      [ Common.Tag.section [ form context ] ]
  in
  let open Vif.Response.Syntax in
  let* () = Vif.Response.with_tyxml request html in
  Vif.Response.respond `OK
