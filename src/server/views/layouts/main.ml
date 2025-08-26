let navbar user ~can_create_albums ?(always_visible_navbar_items = [])
    ?(additional_menu_items = []) title =
  (* Tyxml.Html overrides title *)
  let title_ = title in
  let open Tyxml.Html in
  let sep = span ~a:[ a_class [ "navbar-right-now" ] ] [] in
  let menu_items =
    let login =
      match user with
      | Model.User.Anonymous _ ->
          div
            ~a:[ a_class [ "navbar-item" ] ]
            [
              a
                ~a:[ a_href "/signin" ] (* TODO: proper route with base url *)
                [
                  button
                    ~a:[ a_class [ "button"; "is-light" ] ]
                    [ txt "Sign-in" ];
                ];
            ]
      | Registered _ ->
          div
            ~a:[ a_class [ "navbar-item" ] ]
            [
              a
                ~a:[ a_href "/api/user/signout" ]
                  (* TODO: proper route with base url *)
                [
                  button
                    ~a:[ a_class [ "button"; "is-light" ] ]
                    [ txt "Sign-out" ];
                ];
            ]
    in
    let items =
      if not can_create_albums then [ login ]
      else
        div
          ~a:[ a_class [ "navbar-item" ] ]
          [
            a
              ~a:[ a_href "/album/create" ]
                (* TODO: proper route with base url *)
              [ button ~a:[ a_class [ "button" ] ] [ txt "New Album" ] ];
          ]
        :: [ login ]
    in
    let additional_menu_items =
      List.map additional_menu_items ~f:(fun item ->
          div ~a:[ a_class [ "navbar-item" ] ] item)
    in
    List.concat [ additional_menu_items; items ]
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
  let menu_id = "navMenu" in
  let burger =
    let span = span ~a:[ a_aria "expanded" [ "false" ] ] [] in
    a
      ~a:
        [
          a_class [ "navbar-burger" ];
          a_role [ "button" ];
          a_user_data "target" ("#" ^ menu_id);
          a_aria "label" [ "menu" ];
          a_aria "expanded" [ "false" ];
        ]
      [ span; span; span ]
  in
  nav
    ~a:
      [
        a_class [ "navbar"; "has-shadow" ];
        a_role [ "navigation" ];
        a_aria "label" [ "main navigation" ];
      ]
    [
      div
        ~a:[ a_class [ "navbar-brand" ] ]
        ((branding :: sep :: title :: sep :: always_visible_navbar_items)
        @ [ burger ]);
      div ~a:[ a_class [ "navbar-menu" ]; a_id menu_id ] menu_items;
    ]

let make request user ~css ?(js = []) ?(site_title = "Photocaml") ~title
    ?(additional_meta_items : Html_types.head_content_fun Tyxml_html.elt list =
      []) ?always_visible_navbar_items ?additional_menu_items ?(body_data = [])
    content =
  let open Lwt.Syntax in
  let css_href = Format.sprintf "/static/%s" css in
  let+ navbar =
    let+ can_create_albums = Model.Rights.can_create_albums request user in
    navbar user ~can_create_albums ?always_visible_navbar_items
      ?additional_menu_items title
  in
  let open Tyxml.Html in
  let js =
    List.map ("all_pages.bc.js" :: js) ~f:(fun s ->
        let src = Format.sprintf "/static/%s" s in
        script ~a:[ a_src src; a_script_type `Module ] (txt ""))
  in
  let body_data =
    List.map body_data ~f:(fun (name, value) -> a_user_data name value)
  in
  let meta =
    meta
      ~a:[ a_name "viewport"; a_content "width=device-width, initial-scale=1" ]
      ()
    :: additional_meta_items
  in
  let content = div ~a:[ a_class [ "pc-content" ] ] content in
  html
    (head
       (title (txt site_title))
       (link ~rel:[ `Stylesheet ] ~href:css_href () :: meta))
    (body ~a:body_data (navbar :: content :: js))
