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
  a
    ~a:
      (a_id (Format.sprintf "thumb-%s" key)
      :: a_class [ "pswp-gallery__item"; "item" ]
      :: a_href src :: a_target "_blank" :: data_attributes)
    (img
       ~a:[ a_class [ "thumb" ]; a_loading `Lazy ]
       ~src:msrc ~alt:"Thumbnail" ()
    :: badge)

let html config request user album =
  let* images = Dream.sql request (Image.owned_by_user user ~not_in:album) in
  let images =
    List.map images ~f:(Gallery.prepare_image ~comment_count:0 ~config)
  in
  let images_html =
    (* TODO: pagination or javascript based lazy load. The loading=lazy
       attribute is not working as expected *)
    List.map images ~f:Fragment.gallery_item |> Gallery_utils.gallery_container
  in
  let open Lwt.Syntax in
  let* html =
    let site_title = Printf.sprintf "Photocaml - %s" album.name in
    let title = Printf.sprintf "Add image to %s" album.name in
    Layouts.Main.make request (Registered user) ~css:"_album.css" ~site_title
      ~title [ images_html ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html |> Lwt_result.ok
