let route ~album_uuid = Format.sprintf "/album/%s/upload" album_uuid

let form request (album : Model.Album.t) =
  let csrf_token = Dream.csrf_token request in
  let open Tyxml.Html in
  let action = Format.sprintf "/api/album/%a/upload" Utils.Uuid.pp album.uuid in
  form
    ~a:[ a_method `Post; a_action action; a_enctype "multipart/form-data" ]
    [
      input
        ~a:[ a_input_type `Hidden; a_name "dream.csrf"; a_value csrf_token ]
        ();
      input
        ~a:
          [
            (* https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/input/file *)
            a_input_type `File;
            a_multiple ();
            a_name "f_image";
            a_accept [ "image/jpeg" ] (* image/* *);
          ]
        ();
      input ~a:[ a_input_type `Submit; a_value "Upload image" ] ();
    ]

let html request user ~can_create_albums album =
  let html =
    Layouts.Main.make (Registered user) ~can_create_albums ~css:"_home.css"
      ~title:"Upload"
      [ form request album ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html
