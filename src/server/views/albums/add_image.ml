open! Model
open! Result.Infix
open Common
module Log = (val Config.sub_log "photocaml.view.album.add")

let route (album : Album.t) =
  Format.sprintf "/album/%s/add" (Uuidm.to_string album.uuid)

let route_with_offset (album : Album.t) offset =
  Format.sprintf "/album/%s/add/%i" (Uuidm.to_string album.uuid) offset

let gallery_item ~checked ({ Messages.Image.key; src; msrc; _ } as item) =
  let open Tyxml.Html in
  let data_attributes = Gallery_utils.data_attributes item in
  let form =
    div
      ~a:[ a_class [ "checkbox-container" ] ]
      [
        (let a =
           [
             a_class [ "checkbox" ];
             a_name "img";
             a_input_type `Checkbox;
             a_value key;
           ]
         in
         let a = if checked then a_checked () :: a else a in
         input ~a ());
      ]
  in
  div
    ~a:[ a_class [ "pswp-gallery__item"; "item"; "is-clickable" ] ]
    [
      a
        ~a:
          (a_id (Format.sprintf "thumb-%s" key)
          :: a_href src :: a_target "_blank" :: data_attributes)
        [
          img
            ~a:[ a_class [ "thumb" ]; a_loading `Lazy ]
            ~src:msrc ~alt:item.filename ();
        ];
      form;
      (* todo reuse overlay and functions from fragment *)
    ]

let html context request ~offset user album ~already_selected_images =
  let limit = 20 in
  let+ images =
    Context.sql context (Image.owned_by_user user ~offset ~limit ~not_in:album)
  in
  Log.debug (fun l -> l "%i IMAGES" (List.length images));
  let config = Context.config context in
  let images =
    List.rev_map images ~f:(Gallery.prepare_image ~comment_count:0 ~config)
  in
  let selected =
    List.map ~f:Uuidm.to_string already_selected_images |> String.Set.of_list
  in
  let selected, images =
    List.fold_left images ~init:(selected, [])
      ~f:(fun (selected, acc) (image : Messages.Image.t) ->
        let selected' = String.Set.remove image.key selected in
        let checked = not (Equal.physical selected selected') in
        (selected', gallery_item ~checked image :: acc))
  in
  let images_html = Gallery_utils.gallery_container ~noscript:false images in
  let images_form_html, form_submit =
    let next = route_with_offset album (offset + limit) in
    let previous = route_with_offset album (offset - limit) in
    let open Tyxml.Html in
    let form_id = "add-images-form" in
    let form_submit =
      [
        div
          [
            button
              ~a:
                [
                  a_class [ "button"; "is-primary" ];
                  a_form form_id;
                  a_button_type `Submit;
                ]
              [ txt "Add selected images" ];
          ];
      ]
    in
    let form_content =
      let csrf_token = Csrf.get_token context in
      [
        input ~a:[ a_hidden (); a_name "dream.csrf"; a_value csrf_token ] ();
        div ~a:[ a_class [ "block" ] ] [ images_html ];
        div
          ~a:[ a_class [ "hidden" ] ]
          (String.Set.fold
             (fun key acc ->
               let a =
                 [
                   a_name "img";
                   a_input_type `Checkbox;
                   a_value key;
                   a_checked ();
                 ]
               in
               input ~a () :: acc)
             selected []);
      ]
    in
    let prev_next_buttons =
      let next =
        div
          ~a:[ a_class [ "control" ] ]
          [
            button
              ~a:
                [
                  a_class [ "button" ]; a_button_type `Submit; a_formaction next;
                ]
              [ txt "Next" ];
          ]
      in
      let prev =
        div
          ~a:[ a_class [ "control" ] ]
          [
            button
              ~a:
                [
                  a_class [ "button" ];
                  a_button_type `Submit;
                  a_formaction previous;
                ]
              [ txt "Previous" ];
          ]
      in
      div
        ~a:[ a_class [ "field"; "block"; "is-grouped"; "is-grouped-centered" ] ]
      @@ if offset <= 0 then [ next ] else [ prev; next ]
    in
    ( form
        ~a:[ a_id form_id; a_action (route album); a_method `Post ]
        (List.concat [ form_content; [ prev_next_buttons ] ]),
      form_submit )
  in
  let html =
    let site_title = Printf.sprintf "Photocaml - %s" album.name in
    let title = Printf.sprintf "Add image to %s" album.name in
    Layouts.Main.make context (Registered user) ~css:"_album.css" ~site_title
      ~title
      [ Common.Tag.section [ images_form_html ] ]
      ~additional_menu_items:[ form_submit ]
  in
  let open Vif.Response.Syntax in
  let* () = Vif.Response.with_tyxml request html in
  Vif.Response.respond `OK
