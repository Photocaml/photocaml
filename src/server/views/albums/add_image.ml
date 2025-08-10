open! Model
open! Lwt_result.Syntax
open Common

let log = Config.sub_log "photocaml.view.album.add"
let route ~album_uuid = Format.sprintf "/album/%s/add" album_uuid

let gallery_item ({ Messages.Image.key; src; msrc; comment_count; _ } as item) =
  let open Tyxml.Html in
  let badge =
    if comment_count > 0 then
      [
        span
          ~a:[ a_class [ "comment-count"; "tag"; "is-white" ] ]
          [ txt @@ string_of_int comment_count ];
      ]
    else []
  in
  let data_attributes = Gallery_utils.data_attributes item in
  let form =
    div
      ~a:[ a_class [ "checkbox-container" ] ]
      [
        input
          ~a:
            [
              a_class [ "checkbox" ];
              a_name "img";
              a_input_type `Checkbox;
              a_value key;
            ]
          ();
      ]
  in
  a
    ~a:
      (a_id (Format.sprintf "thumb-%s" key)
      :: a_class [ "pswp-gallery__item"; "item" ]
      :: a_href src :: a_target "_blank" :: data_attributes)
    (img
       ~a:[ a_class [ "thumb" ]; a_loading `Lazy ]
       ~src:msrc ~alt:"Thumbnail" ()
    :: form :: badge)

let html config request user album =
  let* images = Dream.sql request (Image.owned_by_user user ~not_in:album) in
  let images =
    List.map images ~f:(Gallery.prepare_image ~comment_count:0 ~config)
  in
  let csrf_token = Dream.csrf_token request in
  let images_html =
    (* TODO: pagination or javascript based lazy load. The loading=lazy
       attribute is not working as expected *)
    List.map images ~f:gallery_item |> Gallery_utils.gallery_container
  in
  let images_form_html =
    let open Tyxml.Html in
    form
      ~a:[ a_action ""; a_method `Post ]
      [
        input ~a:[ a_hidden (); a_name "dream.csrf"; a_value csrf_token ] ();
        button ~a:[ a_button_type `Submit ] [ txt "+" ];
        images_html;
      ]
  in
  let open Lwt.Syntax in
  let* html =
    let site_title = Printf.sprintf "Photocaml - %s" album.name in
    let title = Printf.sprintf "Add image to %s" album.name in
    Layouts.Main.make request (Registered user) ~css:"_album.css" ~site_title
      ~title [ images_form_html ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html |> Lwt_result.ok
