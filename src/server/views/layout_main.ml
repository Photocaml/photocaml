let navbar ?(additional_menu_items = []) title =
  (* Tyxml.Html overrides title *)
  let title_ = title in
  let open Tyxml.Html in
  let sep = span ~a:[ a_class [ "navbar-right-now" ] ] [] in
  let menu_items =
    let login =
      div
        ~a:[ a_class [ "navbar-item" ] ]
        [
          button
            ~a:[ a_class [ "button"; "is-light" ]; a_disabled () ]
            [ txt "Login" ];
        ]
    in
    List.concat [ additional_menu_items; [ login ] ]
  in
  let branding =
    a
      ~a:[ a_class [ "navbar-item" ]; a_href "/" ]
      [
        img
          ~a:[ a_class [ "brand-logo" ] ]
          ~src:"/static/images/aperture.svg" ~alt:"Photocaml logo" ();
      ]
  in
  let title =
    a
      ~a:[ a_class [ "navbar-item"; "navbar-title" ] ]
      [ h1 ~a:[ a_class [ "title" ] ] [ txt title_ ] ]
  in
  nav
    ~a:
      [
        a_class [ "navbar"; "has-shadow" ];
        a_role [ "navigation" ];
        a_aria "label" [ "main navigation" ];
      ]
    [
      div ~a:[ a_class [ "navbar-brand" ] ] [ branding; sep; title; sep ];
      div ~a:[ a_class [ "navbar-menu" ] ] menu_items;
    ]

let make ~css ~title ?additional_menu_items content =
  let css_href = Format.sprintf "/static/%s" css in
  let navbar = navbar ?additional_menu_items title in
  let open Tyxml.Html in
  html
    (head
       (title (txt "Photocaml"))
       [
         meta
           ~a:
             [
               a_name "viewport";
               a_content "width=device-width, initial-scale=1";
             ]
           ();
         link ~rel:[ `Stylesheet ] ~href:css_href ();
       ])
    (body (navbar :: content))
