val make :
  Model.User.id ->
  (* TODO we should not start passing single auth-related parameters, maybe a
     map or another more generic mechanism should be used. *)
  can_create_albums:bool ->
  css:string ->
  ?js:string list ->
  title:string ->
  ?additional_meta_items:Html_types.head_content_fun Tyxml_html.elt list ->
  ?always_visible_navbar_items:
    [< Html_types.div_content_fun > `Div `A `Span ] Tyxml.Html.elt list ->
  ?additional_menu_items:
    [< Html_types.div_content_fun > `Div `A `Span ] Tyxml_html.elt list ->
  ?body_data:(string * string) list ->
  [< Html_types.flow5 > `Nav `Script ] Tyxml_html.elt list ->
  [> Html_types.html ] Tyxml_html.elt
(** Makes a new layout with given content. A few customization slots are
    provided:

    - [css] to provide custom css files that will be added to the head
    - [js] to provide custom script files that will be added to the end of the
      body
    - [title] to specify the title in the navbar
    - [always_visible_navbar_items] to add items to the always-shown navbar
    - [additional_menu_items] to fill the navbar menu (hamburger on mobile)
    - [body_data] to provide data-attributes for the body tag *)
