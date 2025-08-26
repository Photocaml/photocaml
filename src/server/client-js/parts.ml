open Brr
open Brr_lwd
open Utils

let thumb_data
    { Messages.Image.key;
      width;
      height;
      tileType;
      tileUrl;
      tileSize;
      tileOverlap;
      maxWidth;
      maxHeight;
      maxZoomWidth;
      thumbCropped;
      _
    } =
  let orientation = if maxWidth > maxHeight then "horizontal" else "vertical" in
  [ user_data "img-key" key; user_data "orientation" orientation;
    user_data "cropped" thumbCropped;
    user_data "pswp-width" @@ string_of_int width;
    user_data "pswp-height" @@ string_of_int height;
    user_data "pswp-max-width" @@ string_of_int maxWidth;
    user_data "pswp-max-height" @@ string_of_int maxHeight;
    user_data "pswp-tile-type" tileType; user_data "pswp-tile-url" tileUrl;
    user_data "pswp-tile-size" @@ string_of_int tileSize;
    user_data "pswp-tile-overlap" @@ string_of_int tileOverlap;
    user_data "pswp-max-zoom-width" @@ string_of_int maxZoomWidth ]

let render_thumb page_info ~comment_count
    ~(reactions : int Std_js.String.Map.t Lwd.t)
    ({ Messages.Image.key; src; msrc; filename; _ } as item) =
  let overlay =
    let badges =
      let badge ?(at = []) content =
        Elwd.div
          ~at:
            (pc "action-button" :: pc "tag" :: pc "is-white" :: pc "is-medium"
           :: pc "is-rounded" :: pc "is-hoverable" :: at)
          content
      in
      let reactions =
        Lwd.map reactions ~f:(fun map ->
            String.Map.fold
              (fun emoji count acc ->
                let visibility = if count > 0 then c "visible" else At.void in
                let link =
                  Elwd.a
                    ~at:[`P visibility; pc "badge-reaction"]
                    ~ev:
                      [ `P
                          (Elwd.handler Ev.click (fun ev ->
                               Ev.prevent_default ev;
                               Ev.stop_propagation ev;
                               Req.put_reaction ~item_uuid:key page_info emoji
                               |> ignore)) ]
                    [ `R
                        (badge
                           [`P (El.txt' (Printf.sprintf "%s %i" emoji count))])
                    ]
                in
                Lwd_seq.concat (Lwd_seq.element link) acc)
              map Lwd_seq.empty)
      in
      let comment_visibility =
        Lwd.map comment_count ~f:(fun i ->
            if i > 0 then c "visible" else At.void)
      in
      [ `R
          (badge
             ~at:[`R comment_visibility]
             [ `R
                 (Elwd.a
                    ~at:
                      [ `P (user_data "link-type" "item");
                        `P (user_data "item-key" key) ]
                    [ `R
                        (Lwd.map comment_count ~f:(fun c ->
                             El.txt' ("💬 " ^ string_of_int c))) ]) ]);
        `S (Lwd_seq.lift reactions) ]
    in
    let feature =
      (* TODO check that the user has edit rights on the album *)
      match page_info with
      | Share _ -> []
      | Album album_uuid ->
          [ `R
              (Elwd.div
                 ~at:
                   [ pc "action-button"; pc "tag"; pc "is-white";
                     pc "is-medium"; pc "is-rounded"; pc "is-hoverable" ]
                 [ `R
                     (Elwd.a
                        ~at:[`P (At.title (j "Set featured image"))]
                        ~ev:
                          [ `P
                              (Elwd.handler Ev.click (fun ev ->
                                   Ev.prevent_default ev;
                                   Ev.stop_propagation ev;
                                   Req.put_album ~album_uuid
                                     ~featured_item:(Some key) ()
                                   |> ignore)) ]
                        [`P (El.txt' "⭐️")]) ]) ]
    in
    let dl_button ~src ~filename ~helptext content =
      El.div
        ~at:
          [ c "action-button"; c "tag"; c "is-white"; c "is-medium";
            c "is-rounded"; c "is-hoverable" ]
        [ El.a
            ~at:
              [ At.href (j src); At.download (j filename);
                At.title (j helptext);
                At.v (j "onclick") (j "event.stopPropagation();") ]
            content ]
    in
    let full_filename =
      let max_size = string_of_int (max item.width item.height) in
      String.concat ~sep:"."
      @@
      match List.rev (String.split_on_char ~by:'.' item.filename) with
      | ext :: name -> List.rev_append name [max_size; ext]
      | name -> List.rev_append name [max_size]
    in
    let row = Elwd.div ~at:[pc "item-overlay-row"] in
    Elwd.div
      ~at:[pc "item-overlay"]
      [ `R
          (row
             (List.concat
                [ feature;
                  [ `P
                      (dl_button ~src ~filename:full_filename
                         ~helptext:"Télécharger l'image"
                         [El.txt' "💾"]);
                    `P
                      (dl_button ~src:item.original_src ~filename
                         ~helptext:"Télécharger l'image d'origine"
                         [El.txt' "💾 ⭐️"]) ] ])); `R (row badges) ]
  in
  let thumb_data = thumb_data item in
  Elwd.div
    ~at:
      [ pc "pswp-gallery__item"; pc "item"; pc "is-clickable";
        `P (user_data "img-key" key) ]
    [ `P
        (El.a
           ~at:
             (At.id (j (Printf.sprintf "thumb-%s" key))
             :: At.href (j src)
             :: thumb_data)
           [ El.img
               ~at:
                 [ c "thumb"; At.src (j msrc); At.v (j "alt") (j filename);
                   At.v (j "loading") (j "lazy") ]
               () ]); `R overlay ]

let render_comment ?thumb_click_action ~delete_action
    { Messages.Comment.uuid; item_uuid; text; username; editor; _ } =
  let media_left =
    Option.map2
      (fun action item_uuid ->
        let src = Route.item item_uuid "thumb" |> j in
        r
        @@ Elwd.div
             ~at:[`P (c "media-left")]
             [ `R
                 (Elwd.a
                    ~ev:
                      [ `P
                          (Elwd.handler Ev.click (fun ev ->
                               Ev.prevent_default ev;
                               action ~item_uuid)) ]
                    [ `P
                        (El.img
                           ~at:
                             [ At.src src; c "image"; c "is-64x64";
                               c "thumb-cropped" ]
                           ()) ]) ])
      thumb_click_action item_uuid
  in
  let delete =
    if not editor then None
    else
      Some
        (`R
           (Elwd.div
              ~at:[`P (c "media-right")]
              [ `R
                  (Elwd.button
                     ~at:[`P (c "delete")]
                     ~ev:
                       [ `P
                           (Elwd.handler Ev.click (fun ev ->
                                Ev.prevent_default ev;
                                ignore @@ delete_action ~comment_uuid:uuid)) ]
                     []) ]))
  in
  let body =
    p
      (El.div
         ~at:[c "media-content"]
         [ El.p [El.strong ~at:[c "username"] [El.txt' username]];
           El.p ~at:[c "comment_text"] [El.txt' text] ])
  in
  let children = List.filter_map ~f:Fun.id [media_left; Some body; delete] in
  Elwd.div
    ~at:[`P (c "block")]
    (`R (Elwd.article ~at:[`P (c "media")] children) :: [])
