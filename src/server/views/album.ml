module S = Session
open Model
module Cache = Files.Cache
open Common

let log = Config.sub_log "photocaml.album_view"
let sort_button = Components.Icons_dropdown.view Components_defs.sort_select

let html request ~share_key ~is_share ?item_key:active_item_key ~config
    ~all_comments album images =
  let open Lwt.Syntax in
  let csrf_token = Dream.csrf_token request in
  let session = Session.of_request request in
  let* user = Session.get_user session in
  let user = Result.get_exn user in
  let* can_edit_album =
    Model.Rights.can request user (Model.Rights.Album (album, `Edit))
  in
  let current_item = ref None in
  let* images =
    Lwt_list.map_p
      (fun (img : Image.t) ->
        let%lwt comment_count =
          Dream.sql request (Comment.count_for_item img album)
        in
        Option.iter
          (fun uuid ->
            let item_key = Uuidm.to_binary_string img.uuid in
            if String.equal item_key uuid then current_item := Some img)
          active_item_key;
        let comment_count = Result.get_or ~default:0 comment_count in
        Lwt.return @@ Albums.Gallery.prepare_image ~comment_count ~config img)
      images
  in
  let images_script =
    let open Tyxml.Html in
    let src =
      Format.sprintf "window.slides_data = '%s'"
      @@ Messages.Image.Marshal.encode_multiple images
    in
    script (txt src)
  in
  let images_html = List.map images ~f:Fragment.gallery_item in
  let always_visible_navbar_items =
    let open Tyxml.Html in
    [ div ~a:[ a_class [ "navbar-item" ] ] [ sort_button ] ]
  in
  let additional_menu_items =
    let open Tyxml.Html in
    [
      button
        ~a:[ a_id "share_btn"; a_class [ "button" ] ]
        [ strong [ txt "Partager" ] ];
    ]
    ::
    (if not can_edit_album then []
     else
       let album_uuid = Uuidm.to_string album.uuid in
       [
         [
           a
             ~a:[ a_href (Albums.Add_image.route album) ]
             [
               button
                 ~a:[ a_id "add_image_btn"; a_class [ "button" ] ]
                 [ txt "Add image" ];
             ];
         ];
         [
           a
             ~a:[ a_href (Albums.Upload_image.route ~album_uuid) ]
             [
               button
                 ~a:[ a_id "upload_image_btn"; a_class [ "button" ] ]
                 [ txt "Upload image" ];
             ];
         ];
       ])
  in
  let columns =
    let comments =
      log.debug (fun l -> l "Found %i comments" (List.length all_comments));
      List.rev_map all_comments ~f:(fun (c : Comment.t) ->
          let key = Uuidm.to_string c.item.uuid in
          let src = Route.item key "thumb" in
          Comment.to_message user c |> Fragment.comment_with_thumbnail ~key ~src)
    in
    Tag.section
      [
        Tag.columns
          [
            Tag.column ~c:[ "is-four-fifths" ]
              [ Gallery_utils.gallery_container images_html ];
            Tag.column
              [
                Fragment.panel
                  ~a:[ Tyxml.Html.a_id "last-comments" ]
                  ~title:"Derniers commentaires"
                  [ Tyxml.Html.noscript comments ];
              ];
          ];
      ]
  in
  let body_data =
    if is_share then [ ("share-key", share_key) ]
    else [ ("album-key", Uuidm.to_string album.uuid); ("share-key", share_key) ]
  in
  let additional_meta_items =
    match !current_item with
    | Some item ->
        let key = Uuidm.to_string item.uuid in
        let src = Route.item key "full" in
        let src = Format.sprintf "%s%s" config.base_url src in
        let width, height = Cache.full_size ~config item in
        Tag.Meta.og_image ~src ~width ~height
    | None -> []
  in
  let* html =
    let photoswipe_container = Tyxml.Html.(div ~a:[ a_id "photoswipe" ] []) in
    Layouts.Main.make request user ~css:"_album.css"
      ~js:[ "_album.js"; "album_js.bc.js" ]
      ~title:album.name ~additional_meta_items ~always_visible_navbar_items
      ~additional_menu_items ~body_data
      [
        Sidebar.html ~csrf_token ~user;
        columns;
        photoswipe_container;
        images_script;
      ]
  in
  Lwt.return @@ Format.asprintf "%a" (Tyxml.Html.pp ()) html

let show_images ~(context : Config.Context.t) ?item_key ~is_share ~all_comments
    request album images =
  let images =
    List.sort
      ~cmp:(fun i1 i2 ->
        (* is that sort function cursed ? *)
        match
          ( Metadata.date_time_original i1.Image.metadata,
            Metadata.date_time_original i2.Image.metadata )
        with
        | Some date, Some date' ->
            let date_cmp = String.compare date date' in
            (* In very fast bursts images can have the same timestamp *)
            if date_cmp = 0 then
              String.compare i1.Image.source.filename i2.source.filename
            else date_cmp
        | _, _ -> String.compare i1.Image.source.filename i2.source.filename)
      images
  in
  let share_key = Option.value ~default:"" context.share_key in
  let%lwt html =
    html request ~config:context.config ~share_key ?item_key ~is_share
      ~all_comments album images
  in
  Dream.html html
