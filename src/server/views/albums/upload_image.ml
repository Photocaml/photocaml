let route ~album_uuid = Format.sprintf "/album/%s/upload" album_uuid

let form context (album : Model.Album.t) =
  let csrf_token = Csrf.get_token context in
  let open Tyxml.Html in
  let action = Format.sprintf "/api/album/%a/upload" Uuidm.pp album.uuid in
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

let html context request user album =
  let html =
    Layouts.Main.make context (Registered user) ~css:"_home.css" ~title:"Upload"
      [ form context album ]
  in
  let open Vif.Response.Syntax in
  let* () = Vif.Response.with_tyxml request html in
  Vif.Response.respond `OK
