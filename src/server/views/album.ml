module S = Session
open Model
module Cache = Files.Cache
open Common
open Shared

let log = Config.sub_log "photocaml.album_view"
let sort_button = Components.Icons_dropdown.view Components_defs.sort_select

let html config request ?item_key:active_item_key ~all_comments page_content
    images =
  let open Lwt.Syntax in
  let csrf_token = Dream.csrf_token request in
  let session = Session.of_request request in
  let* user = Session.get_user session in
  let user = Result.get_exn user in
  let current_item = ref None in
  let* images =
    Lwt_list.map_p
      (fun (img : Image.t) ->
        let%lwt comment_count =
          Dream.sql request (Comment.count_for_item img page_content)
        in
        Option.iter
          (fun uuid ->
            let item_key = Uuidm.to_string img.uuid in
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
    [
      div ~a:[ a_class [ "navbar-item" ]; a_id "ws-status-indicator" ] [];
      div ~a:[ a_class [ "navbar-item" ] ] [ sort_button ];
    ]
  in
  let* can_edit_album =
    match page_content with
    | Types.Share _ -> Lwt.return None
    | Album album ->
        let+ b =
          Model.Rights.can request user (Model.Rights.Album (album, `Edit))
        in
        if b then Some album else None
  in
  let* additional_menu_items =
    let open Tyxml.Html in
    let share_ui =
      let open Lwt_result.Syntax in
      match page_content with
      | Share share ->
          Lwt_result.return
          @@ [
               button
                 ~a:
                   [
                     a_id "share_btn";
                     a_class [ "button"; "share-link" ];
                     a_user_data "share-key" (Uuidm.to_string share.key);
                   ]
                 [ strong [ txt "Partager" ] ];
             ]
      | Album album ->
          let+ shares = Dream.sql request (Share.with_album album) in
          let form_action =
            Format.asprintf "/album/%a/share" Uuidm.pp album.uuid
          in
          let csrf_token = Dream.csrf_token request in
          let new_share_form =
            div
              ~a:[ a_class [ "dropdown-item" ] ]
              [
                form
                  ~a:[ a_action form_action; a_method `Post ]
                  [
                    input
                      ~a:
                        [ a_hidden (); a_name "dream.csrf"; a_value csrf_token ]
                      ();
                    div
                      ~a:[ a_class [ "field"; "has-addons" ] ]
                      [
                        div
                          ~a:[ a_class [ "control" ] ]
                          [
                            input
                              ~a:
                                [
                                  a_class [ "input" ];
                                  a_name "f_name";
                                  a_input_type `Text;
                                  a_placeholder "Nom du partage";
                                ]
                              ();
                          ];
                        div
                          ~a:[ a_class [ "control" ] ]
                          [
                            button
                              ~a:[ a_class [ "button" ]; a_button_type `Submit ]
                              [ txt "Créer" ];
                          ];
                      ];
                  ];
              ]
          in
          let share_links =
            List.map shares ~f:(fun { Share.key; name; _ } ->
                let key = Uuidm.to_string key in
                let url = Format.asprintf "/share/%s" key in
                let desc =
                  let key = span ~a:[ a_class [ "tag" ] ] [ txt key ] in
                  match name with None -> [ key ] | Some n -> [ txt n; key ]
                in
                a
                  ~a:
                    [
                      a_class [ "dropdown-item"; "share-link" ];
                      a_href url;
                      a_user_data "share-key" key;
                    ]
                  desc)
          in
          [
            div
              ~a:
                [
                  a_id "share-dropdown"; a_class [ "dropdown"; "is-hoverable" ];
                ]
              [
                div
                  ~a:[ a_class [ "dropdown-trigger" ] ]
                  [
                    button
                      ~a:[ a_class [ "button" ] ]
                      [ span [ txt "Partager" ] ];
                  ];
                div
                  ~a:[ a_class [ "dropdown-menu" ] ]
                  [
                    div
                      ~a:[ a_class [ "dropdown-content" ] ]
                      (new_share_form :: share_links);
                  ];
              ];
          ]
    in
    let+ share_ui = Lwt_result.get_or_s ~default:(Lwt.return []) share_ui in
    share_ui
    :: (can_edit_album
       |> Option.map_or ~default:[] @@ fun (album : Album.t) ->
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
          let message = Comment.to_message user c in
          match c.item with
          | None -> Fragment.comment message
          | Some item ->
              let key = Uuidm.to_string item.uuid in
              let src = Route.item key "thumb" in
              Fragment.comment_with_thumbnail ~key ~src message)
    in
    let mobile_help =
      let open Tyxml.Html in
      article
        ~a:[ a_class [ "message"; "is-hidden-desktop" ] ]
        [
          div
            ~a:[ a_class [ "message-body" ] ]
            [
              txt
                "❔ Un appui long sur une photo affiche les actions disponibles.";
            ];
        ]
    in
    Tag.section
      [
        Tag.columns
          [
            Tag.column ~c:[ "is-four-fifths" ]
              [ mobile_help; Gallery_utils.gallery_container images_html ];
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
    match page_content with
    | Share share -> [ ("share-key", Uuidm.to_string share.Share.key) ]
    | Album album -> [ ("album-key", Uuidm.to_string album.Album.uuid) ]
  in
  let* featured_item =
    let album =
      match page_content with Share { Share.album; _ } | Album album -> album
    in
    Option.map_or ~default:Lwt.return_none
      (fun id ->
        let%lwt result = Dream.sql request (Image.find_by_id ~id) in
        Lwt.return (Result.to_opt result))
      album.featured_item_id
  in
  let additional_meta_items =
    match (!current_item, page_content, featured_item) with
    | Some item, Share { Share.key; _ }, _ ->
        let item_key = Uuidm.to_string item.uuid in
        let share_key = Uuidm.to_string key in
        let src = Route.share_item ~share_key item_key "full" in
        let src = Format.sprintf "%s%s" config.base_url src in
        let width, height = Cache.full_size ~config item in
        Tag.Meta.og_image ~src ~width ~height
    | None, Share { Share.key; _ }, Some featured_item ->
        let item_key = Uuidm.to_string featured_item.uuid in
        let share_key = Uuidm.to_string key in
        let src = Route.share_item ~share_key item_key "full" in
        let src = Format.sprintf "%s%s" config.base_url src in
        let width, height = Cache.full_size ~config featured_item in
        Tag.Meta.og_image ~src ~width ~height
    | _, _, _ -> []
  in
  let title =
    match page_content with
    | Share { Share.album; _ } -> album.name
    | Album { Album.name; _ } -> name
  in
  let* html =
    let photoswipe_container = Tyxml.Html.(div ~a:[ a_id "photoswipe" ] []) in
    Layouts.Main.make request user ~css:"_album.css"
      ~js:[ "_album.js"; "album_js.bc.js" ]
      ~title ~additional_meta_items ~always_visible_navbar_items
      ~additional_menu_items ~body_data
      [
        Sidebar.html ~csrf_token ~user;
        columns;
        photoswipe_container;
        images_script;
      ]
  in
  Lwt.return @@ Format.asprintf "%a" (Tyxml.Html.pp ()) html

let show_images (config : Config.t) ?item_key ~all_comments request page_content
    images =
  let%lwt html =
    html config request ?item_key ~all_comments page_content images
  in
  Dream.html html
