open Brr
open Brr_lwd
open Utils

let render_comment ?thumb_click_action ~delete_action
    { Messages.Comment.uuid; item_uuid; text; username; editor; _ } =
  let src = Route.item item_uuid "thumb" |> j in
  let media_left =
    Option.map
      (fun action ->
        r
        @@ Elwd.div
             ~at:[ `P (c "media-left") ]
             [
               `R
                 (Elwd.a
                    ~ev:
                      [
                        `P
                          (Elwd.handler Ev.click (fun ev ->
                               Ev.prevent_default ev;
                               action ~item_uuid));
                      ]
                    [
                      `P
                        (El.img
                           ~at:
                             [
                               At.src src;
                               c "image";
                               c "is-64x64";
                               c "thumb-cropped";
                             ]
                           ());
                    ]);
             ])
      thumb_click_action
  in
  let delete =
    if not editor then None
    else
      Some
        (`R
           (Elwd.div
              ~at:[ `P (c "media-right") ]
              [
                `R
                  (Elwd.button
                     ~at:[ `P (c "delete") ]
                     ~ev:
                       [
                         `P
                           (Elwd.handler Ev.click (fun ev ->
                                Ev.prevent_default ev;
                                ignore @@ delete_action ~comment_uuid:uuid));
                       ]
                     []);
              ]))
  in
  let body =
    p
      (El.div
         ~at:[ c "media-content" ]
         [
           El.p [ El.strong ~at:[ c "username" ] [ El.txt' username ] ];
           El.p ~at:[ c "comment_text" ] [ El.txt' text ];
         ])
  in
  let children = List.filter_map ~f:Fun.id [ media_left; Some body; delete ] in
  Elwd.div
    ~at:[ `P (c "block") ]
    (`R (Elwd.article ~at:[ `P (c "media") ] children) :: [])
