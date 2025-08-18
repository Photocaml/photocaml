module B64 = Base64
open Brr
open Brr_lwd
open Bindings
open Common

let j = Jstr.v
let c s = At.class' (j s)

module Comment = Messages.Comment

module Comments_source (S : sig
  val share_key : string
  val album_key : string option
end) =
struct
  let share_key = S.share_key
  let comments = ref @@ Fut.ok []
  let subscribers = ref []

  let live_comments =
    let open Brr_io in
    let open Fut.Result_syntax in
    let comments = Lwd_table.make () in
    let _ =
      let comment_index : (string, Comment.t Lwd_table.row) Hashtbl.t =
        Hashtbl.create 128
      in
      let+ token =
        let open Fetch in
        let* response = url (Jstr.v "/api/token") in
        match
          Response.headers response |> Headers.find (Jstr.v "X-CSRF-Token")
        with
        | None -> Fut.error (Jv.Error.v (Jstr.v "Failed to get token."))
        | Some token -> Fut.ok token
      in
      let ws, ws' =
        let uri =
          let host, port, scheme =
            let uri = Window.location G.window in
            Uri.
              ( host uri |> Jstr.to_string,
                port uri,
                scheme uri |> Jstr.to_string |> function
                | "http" -> "ws"
                | _ -> "wss" )
          in
          let host =
            match port with
            | Some port -> Printf.sprintf "%s:%i" host port
            | None -> host
          in
          let make_uri =
            Printf.sprintf "%s://%s/api/%s/%s/live-comments" scheme host
          in
          match S.album_key with
          | Some key -> make_uri "album" key
          | None -> make_uri "share" S.share_key
        in
        let ws = Websocket.(create (Jstr.v uri)) in
        (ws, Websocket.as_target ws)
      in
      let _ =
        Ev.listen Ev.open'
          (fun _ ->
            Console.debug [ "Websocket opened, sending token." ];
            Websocket.send_string ws token)
          ws'
      in
      let _ =
        Ev.listen Message.Ev.message
          (fun e ->
            match
              Message.Ev.data (Ev.as_type e)
              |> Jsont_brr.decode Messages.Comment.update_jsont
            with
            | Ok { action = New; values } ->
                List.iter values ~f:(fun (comment : Messages.Comment.t) ->
                    let row = Lwd_table.prepend ~set:comment comments in
                    Hashtbl.add comment_index comment.uuid row)
            | Ok { action = Deleted; values } ->
                List.iter values ~f:(fun { Messages.Comment.uuid; _ } ->
                    let row = Hashtbl.pop_exn comment_index uuid in
                    Lwd_table.remove row)
            | Error err -> Console.error [ "Decoding error: %S"; err ])
          ws'
      in
      Ev.listen Websocket.Ev.close
        (fun _ ->
          (* TODO Try reconnecting *)
          Console.warn [ "Websocket closed" ])
        ws'
    in
    comments

  let subscribe ~(f : Comment.t list -> unit) =
    (* todo: careful, this can only grow... *)
    subscribers := f :: !subscribers;
    ignore
      (let open Fut.Result_syntax in
       let+ comments = !comments in
       f comments)

  let fetch_comments () =
    let open Brr_io in
    let open Fut.Result_syntax in
    Console.log [ "Fetching comments" ];

    let url =
      match S.album_key with
      | Some key -> Printf.sprintf "/api/album/%s/comments" key
      | None -> Printf.sprintf "/api/share/%s/comments" S.share_key
    in
    let result =
      let* response = Fetch.url @@ Jstr.v url in
      let+ json = Fetch.Response.as_body response |> Fetch.Body.text in
      let coms = json |> Jstr.to_string |> Comment.decode_multi_exn in
      coms
    in
    comments := result;
    ignore
      (let+ coms = result in
       List.iter !subscribers ~f:(fun f -> f coms));
    !comments

  let post_comment form_data =
    let open Brr_io in
    let url = Jstr.v "/api/comment/post" in

    let body = Fetch.Body.of_uri_params form_data in
    let init =
      Fetch.Request.init ~body ~method':(Jstr.v "POST")
        ~headers:
          (Fetch.Headers.of_assoc
             [
               ( Jstr.v "Content-Type",
                 Jstr.v "application/x-www-form-urlencoded" );
             ])
        ()
    in
    Fetch.url ~init url

  let delete_comment uuid =
    let open Brr_io in
    let url = Printf.sprintf "/api/comment/delete/%s" uuid in
    let init = Fetch.Request.init ~method':(Jstr.v "DELETE") () in
    Fetch.url ~init @@ Jstr.v url

  let filter_for_item ?(comments = !comments) uuid =
    let open Fut.Result_syntax in
    let+ comments = comments in
    List.filter comments ~f:(fun { Comment.item_uuid; _ } ->
        String.equal item_uuid uuid)

  let of_item uuid = filter_for_item uuid
  let () = ignore @@ fetch_comments ()
end

module On_load () = struct
  let body = G.document |> Document.body
  let clipboard = G.navigator |> Brr_io.Clipboard.of_navigator
  let share_btn = El.select_one_exn ~selector:"#share_btn" ()

  let share_key =
    El.at (Jstr.v "data-share-key") body
    |> Option.get_exn_or "" |> Jstr.to_string

  let album_key =
    El.at (Jstr.v "data-album-key") body |> Option.map Jstr.to_string

  let on_url_copied () =
    Bindings.El.set_inner_html share_btn "<strong>Lien copié !</strong>";
    El.set_at (Jstr.v "disabled") (Some (Jstr.v "true")) share_btn

  let share_action () =
    let base =
      let w = Jv.get Jv.global "window" in
      let l = Jv.get w "location" in
      Jv.get l "origin" |> Jv.to_string
    in
    (* todo: centralize url handling *)
    let url = Printf.sprintf "%s/share/%s" base share_key in
    let open Fut.Result_syntax in
    let+ () = Brr_io.Clipboard.write_text clipboard @@ Jstr.v url in
    on_url_copied ()

  let _ =
    Ev.(
      listen click (fun _ -> ignore @@ share_action ())
      @@ El.as_target share_btn)

  (* ******************** *
   * SLIDES MANIPULATIONS *
   * ******************** *)

  (* todo: move all the photoswipe logic from album.js here with proper bindings !
*)
  let ps_lightbox = El.global_jv "lightbox"
  let gallery_container = El.select_one_exn ~selector:"#gallery" ()

  let initial_slides_data =
    El.global_jv "slides_data" |> Jv.to_string
    |> Messages.Image.Marshal.decode_multiple_exn |> Array.of_list

  let current_slides_data = ref initial_slides_data

  let populate_gallery slides =
    let html =
      let buf = Buffer.create 16 in
      let fmt = Format.formatter_of_buffer buf in
      Array.iter slides ~f:(fun (s : Messages.Image.t) ->
          Format.fprintf fmt "%a" (Tyxml_html.pp_elt ())
          @@ Fragment.gallery_item s);
      Buffer.contents buf
    in
    (* that's very hackish *)
    El.set_inner_html gallery_container html

  let set_item_uuid_uri uuid () =
    let uri =
      Window.get_location G.window |> Utils.Routing.replace_item_uuid ~uuid
    in
    let history = Window.history G.window in
    Result.iter (fun uri -> Window.History.replace_state ~uri history) uri

  (* Initialize the dropdown handlers *)
  let () =
    let random_state = Random.State.make_self_init () in
    Components.Icons_dropdown_js.initialize Components_defs.sort_select
      ~callback:(fun { id; _ } ->
        let slides =
          match id with
          | "sort-clock-ascending" -> initial_slides_data
          | "sort-clock-descending" -> Array.rev initial_slides_data
          | "shuffle" ->
              let copy = Array.copy initial_slides_data in
              Array.shuffle_with random_state copy;
              copy
          | _ -> assert false
        in
        current_slides_data := slides;
        Fut.return
        @@
        (populate_gallery slides;
         Photoswipe.Lightbox.init ps_lightbox))
end

module Main () = struct
  include On_load ()

  module Comments = Comments_source (struct
    let share_key = share_key
    let album_key = album_key
  end)

  module Sidebar = Sidebar_js.On_load (Comments)

  let _dom_parse_from_string =
    let parser = Jv.new' (Jv.get Jv.global "DOMParser") [||] in
    fun s ->
      Jv.call parser "parseFromString"
        [| Jv.of_string s; Jv.of_string "text/html" |]
      |> Document.of_jv |> Document.body |> El.children |> List.hd

  (* On mouse stops/move *)
  let watch_mouse ?target ~on_stop ~on_move () =
    let is_touch event =
      let type_ = Ev.as_type event |> Ev.Pointer.type' |> Jstr.to_string in
      String.equal type_ "touch"
    in
    let ev_target =
      Option.get_lazy (fun () -> Document.as_target G.document) target
    in
    let stopped = ref false in
    let timer = ref (-1) in
    let on_move event =
      G.stop_timer !timer;
      if !stopped then begin
        on_move event;
        stopped := false
      end;
      timer :=
        G.set_timeout ~ms:1500 (fun () ->
            stopped := true;
            on_stop event)
    in
    let on_move event = if not (is_touch event) then on_move event in
    [
      Ev.listen Ev.pointermove on_move ev_target;
      (* We also "wake" on click for cases like user mashing the left/right arrows *)
      Ev.listen Ev.pointerdown on_move ev_target;
    ]

  let show_hide_ui ?target:_ () =
    let ps_lightbox =
      El.find_first_by_selector (Jstr.of_string ".pswp")
      |> Option.get_exn_or "No pswp instance"
    in
    let classes = El.class_list ps_lightbox in
    let on_stop _ = DOM_token_list.remove classes [| "pswp--ui-visible" |] in
    let on_move _ = DOM_token_list.add classes [| "pswp--ui-visible" |] in
    ignore
    @@ watch_mouse ~target:(El.as_target ps_lightbox) ~on_stop ~on_move ()

  (* When photoswipes binds its events *)
  let on_bind_events () =
    let open Photoswipe in
    Lightbox.on Bind_events ~f:show_hide_ui ps_lightbox

  (* When slide change *)
  let on_content_activate () =
    let open Photoswipe in
    Lightbox.on Content_activate
      ~f:(fun content ->
        let key =
          let open Option in
          Slide.(Content.data content |> Data.element)
          >>= El.at (Jstr.v "data-img-key")
          >|= Jstr.to_string
        in
        Option.iter
          (fun uuid ->
            ignore @@ Sidebar.change_current_item uuid;
            set_item_uuid_uri uuid ())
          key)
      ps_lightbox;
    Lightbox.on Destroy ~f:(set_item_uuid_uri "") ps_lightbox

  let show_sidebar () =
    let body = El.select_one_exn ~selector:"body" () in
    El.set_class (Jstr.v "sidebar-open") true body

  let open_item ~open_sidebar key =
    Array.find_idx !current_slides_data ~f:(fun img ->
        String.equal img.Messages.Image.key key)
    |> Option.iter (fun (id, _) ->
           Photoswipe.Lightbox.load_and_open ps_lightbox id gallery_container
           |> Lwt.map (fun () -> if open_sidebar then show_sidebar ())
           |> ignore)

  let scroll_to_item key =
    let selector = Printf.sprintf "#thumb-%s" key in
    let thumb = El.select_one_exn ~selector () in
    El.scroll_into_view ~behavior:`Smooth thumb

  let scroll_to_and_open_item ~open_sidebar key =
    scroll_to_item key;
    open_item ~open_sidebar key

  let open_item_in_url ~open_sidebar () =
    (* Only if nothing is already being shown *)
    if
      Photoswipe.Lightbox.(
        (not (should_open ps_lightbox)) && Option.is_none (pswp ps_lightbox))
    then
      let key = Window.get_location G.window |> Utils.Routing.get_item_key in
      Option.iter (scroll_to_and_open_item ~open_sidebar) key

  (* We need to intercept links that dynamically open images *)
  let on_item_link_click () =
    let set_listener el () =
      let open Ev in
      listen click (fun event ->
          El.at (Jstr.v "data-item-key") el
          |> Option.iter (fun uuid ->
                 Ev.prevent_default event;
                 let uuid = Jstr.to_string uuid in
                 Console.log [ uuid ];
                 set_item_uuid_uri uuid ();
                 open_item_in_url ~open_sidebar:true ()))
      @@ El.as_target el
      |> ignore
    in

    Brr.El.fold_find_by_selector set_listener
      (Jstr.of_string
         "a[data-link-type=\"item\"],button[data-link-type=\"item\"]")
      ()

  (* Show live comments *)
  let last_comments_container =
    El.find_first_by_selector (Jstr.v "#last-comments .panel-content")
    |> Option.get_exn_or "Not such element"

  let last_comments =
    let render_comment { Comment.uuid; item_uuid; text; username; editor; _ } =
      let src = Route.item item_uuid "thumb" |> j in
      let media_left =
        Elwd.div
          ~at:[ `P (c "media-left") ]
          [
            `R
              (Elwd.a
                 ~ev:
                   [
                     `P
                       (Elwd.handler Ev.click (fun ev ->
                            Ev.prevent_default ev;
                            set_item_uuid_uri item_uuid ();
                            open_item_in_url ~open_sidebar:true ()));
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
          ]
      in
      let delete =
        if not editor then []
        else
          [
            `R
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
                                   ignore @@ Comments.delete_comment uuid));
                          ]
                        []);
                 ]);
          ]
      in
      Elwd.div
        ~at:[ `P (c "block") ]
        (`R
           (Elwd.article
              ~at:[ `P (c "media") ]
              (`R media_left
              :: `P
                   (El.div
                      ~at:[ c "media-content" ]
                      [
                        El.p
                          [
                            El.strong ~at:[ c "username" ] [ El.txt' username ];
                          ];
                        El.p ~at:[ c "comment_text" ] [ El.txt' text ];
                      ])
              :: delete))
        :: [])
    in
    let s =
      Lwd_table.map_reduce
        (fun _row value -> Lwd_seq.element (render_comment value))
        Lwd_seq.monoid Comments.live_comments
    in
    Elwd.div ~at:[ `P (At.id (j "last-comments")) ] [ `S (Lwd_seq.lift s) ]

  let () =
    let last_comments = Lwd.observe @@ last_comments in
    let on_invalidate _ =
      ignore @@ G.request_animation_frame
      @@ fun _ -> ignore @@ Lwd.quick_sample last_comments
    in
    El.replace_children last_comments_container
      [| El.to_jv (Lwd.quick_sample last_comments) |];
    Lwd.set_on_invalidate last_comments on_invalidate

  (* Start listening to events and initialize photoswipe *)
  let () =
    on_content_activate ();
    on_item_link_click ();
    on_bind_events ();
    Photoswipe.Lightbox.init ps_lightbox

  (* Open the item indicated in the url when loading the page *)
  let () = open_item_in_url ~open_sidebar:false ()
end

let _ =
  let open Ev in
  listen dom_content_loaded
    (fun _ ->
      let module _ = Main () in
      ())
    (Window.as_target G.window)
