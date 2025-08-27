module B64 = Base64
open Brr
open Brr_lwd
open Bindings
open Common
open Client_js.Utils
module Comment = Messages.Comment

module Comments_source (S : sig
  val page_info : (string, string) Shared.Types.gallery_page_kind
end) =
struct
  let ws_status : [ `Connected | `Disconnected ] Lwd.var = Lwd.var `Disconnected

  let live_comments, live_reactions =
    let open Brr_io in
    let comments = Lwd_table.make () in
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
      match S.page_info with
      | Album key -> make_uri "album" key
      | Share key -> make_uri "share" key
    in
    let retry_delay =
      ref 1
      (* todo move that state to the retry function *)
    in
    let rec connect () = ignore (connect_ ())
    and retry ~s () =
      let incr_delay () = retry_delay := min (!retry_delay * 2) 32 in
      incr_delay ();
      Console.warn [ Printf.sprintf "Websocket closed, reconnecting in %is" s ];
      ignore (G.set_timeout ~ms:(1000 * s) connect)
    and connect_ () =
      let open Fut.Syntax in
      let comment_index : (string, Comment.t Lwd_table.row) Hashtbl.t =
        Hashtbl.create 128
      in
      let+ token = Client_js.Req.get_token () in
      match token with
      | Error _err -> retry ~s:!retry_delay ()
      | Ok token ->
          let ws, ws' =
            let ws = Websocket.(create (Jstr.v uri)) in
            (ws, Websocket.as_target ws)
          in
          let _ =
            Ev.listen Ev.open'
              (fun _ ->
                (* All comments will be send again by the server when re-connecting *)
                Lwd_table.clear comments;
                Console.debug [ "Websocket opened, sending token." ];
                Websocket.send_string ws token)
              ws'
          in
          let _ =
            Ev.listen Message.Ev.message
              (fun e ->
                let data = Message.Ev.data (Ev.as_type e) in
                retry_delay := 1;
                if Equal.poly (Lwd.peek ws_status) `Disconnected then
                  Lwd.set ws_status `Connected;
                if Jstr.equal (j "ping") data then ()
                else
                  match Jsont_brr.decode Messages.Comment.update_jsont data with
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
          let _ =
            Ev.listen Ev.error
              (fun ev -> Console.error [ "Websocket error"; ev ])
              ws'
          in
          Ev.listen Websocket.Ev.close
            (fun _ ->
              Lwd.set ws_status `Disconnected;
              retry ~s:!retry_delay ())
            ws'
          |> ignore
    in
    let () = connect () in
    let comments_reactions =
      Lwd_table.map_reduce
        (fun _row value ->
          let open Lwd_seq in
          match value with
          | { Messages.Comment.kind = Text; _ } -> (element value, empty)
          | { Messages.Comment.kind = Reaction; _ } -> (empty, element value))
        ( Lwd_seq.(empty, empty),
          fun (l, r) (l', r') -> (Lwd_seq.concat l l', Lwd_seq.concat r r') )
        comments
    in
    let comments = Lwd.map comments_reactions ~f:fst in
    let reactions = Lwd.map comments_reactions ~f:snd in
    (comments, reactions)

  let item_live_comments ~item_uuid =
    Lwd_seq.filter
      (fun (comment : Messages.Comment.t) ->
        Option.map_or ~default:false (String.equal item_uuid) comment.item_uuid)
      live_comments

  let item_live_reactions_counts ~item_uuid =
    let map_with_heart = String.Map.singleton "\u{2764}\u{FE0F}" 0 in
    Lwd_seq.fold_monoid
      (fun (comment : Messages.Comment.t) ->
        if
          Option.map_or ~default:false (String.equal item_uuid)
            comment.item_uuid
        then String.Map.singleton comment.reaction 1
        else map_with_heart)
      ( map_with_heart,
        fun h h' -> String.Map.union (fun _key c1 c2 -> Some (c1 + c2)) h h' )
      live_reactions

  let item_comment_count ~item_uuid =
    Lwd_seq.fold_monoid
      (fun (comment : Messages.Comment.t) ->
        if
          Option.map_or ~default:false (String.equal item_uuid)
            comment.item_uuid
        then 1
        else 0)
      (0, ( + )) live_comments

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
end

module On_load () = struct
  let body = G.document |> Document.body
  let clipboard = G.navigator |> Brr_io.Clipboard.of_navigator
  let share_btn = El.find_by_class (j "share-link")

  let ws_status_indicator =
    El.find_first_by_selector (j "#ws-status-indicator")
    |> Option.get_exn_or "Missing #ws-status-indicator element."

  let page_info =
    let share_key =
      El.at (Jstr.v "data-share-key") body |> Option.map Jstr.to_string
    in
    let album_key =
      El.at (Jstr.v "data-album-key") body |> Option.map Jstr.to_string
    in
    match (share_key, album_key) with
    | Some key, _ -> Shared.Types.Share key
    | _, Some key -> Shared.Types.Album key
    | None, None -> failwith "Page should have an album or share key."

  module Context = struct
    let page_info = page_info
  end

  module Comments = Comments_source (Context)
  module Sidebar = Sidebar_js.On_load (Context) (Comments)

  let on_url_copied share_btn =
    Bindings.El.set_inner_html share_btn "<strong>Lien copié !</strong>";
    El.set_at (Jstr.v "disabled") (Some (Jstr.v "true")) share_btn

  let share_action share_btn =
    let base =
      let w = Jv.get Jv.global "window" in
      let l = Jv.get w "location" in
      Jv.get l "origin" |> Jv.to_string
    in
    (* todo: centralize url handling *)
    let url =
      let key =
        match page_info with
        | Shared.Types.Share key -> key
        | Album _ ->
            El.at (Jstr.v "data-share-key") share_btn
            |> Option.get_exn_or "Missing user data"
            |> Jstr.to_string
      in
      Printf.sprintf "%s/share/%s" base key
    in
    let open Fut.Result_syntax in
    let+ () = Brr_io.Clipboard.write_text clipboard @@ Jstr.v url in
    on_url_copied share_btn

  let _ =
    List.iter share_btn ~f:(fun share_btn ->
        Ev.(
          listen click (fun ev ->
              Ev.prevent_default ev;
              ignore @@ share_action share_btn)
          @@ El.as_target share_btn
          |> ignore))

  (* ******************** *
   * SLIDES MANIPULATIONS *
   * ******************** *)

  (* todo: move all the photoswipe logic from album.js here with proper bindings !
*)
  let ps_lightbox = El.global_jv "lightbox"
  let gallery_container () = El.select_one_exn ~selector:"#gallery" ()

  let initial_slides_data =
    El.global_jv "slides_data" |> Jv.to_string
    |> Messages.Image.Marshal.decode_multiple_exn |> Array.of_list

  let current_slides_data = ref initial_slides_data

  let render_gallery items =
    let items =
      Array.fold_left items ~init:[] ~f:(fun acc (item : Messages.Image.t) ->
          let item_uuid = item.key in
          let comment_count = Comments.item_comment_count ~item_uuid in
          let reactions = Comments.item_live_reactions_counts ~item_uuid in
          `R
            (Client_js.Parts.render_thumb page_info ~comment_count ~reactions
               item)
          :: acc)
      |> List.rev
    in
    Elwd.div ~at:[ pid "gallery"; pc "pswp-gallery" ] items

  let populate_gallery items =
    let gallery = Lwd.observe @@ render_gallery items in

    let on_invalidate _ =
      ignore @@ G.request_animation_frame
      @@ fun _ -> ignore @@ Lwd.quick_sample gallery
    in
    El.insert_siblings `Replace (gallery_container ())
      [ Lwd.quick_sample gallery ];
    Lwd.set_on_invalidate gallery on_invalidate

  let back_button_handling () =
    let no_back = ref false in
    let history = Window.history G.window in

    Photoswipe.Lightbox.on Before_open
      ~f:(fun () -> Window.History.push_state history)
      ps_lightbox;
    Photoswipe.Lightbox.on Close
      ~f:(fun () ->
        (* When we close pswp because the back button was pressed we don't want
           to press it a second time. *)
        if !no_back then no_back := false else Window.History.back history)
      ps_lightbox;

    Ev.listen Window.History.Ev.popstate (fun _ev ->
        no_back := true;
        Photoswipe.Lightbox.pswp ps_lightbox
        |> Option.get_exn_or "pswp xore must exists when the event is triggered"
        |> Photoswipe.Core.close)
    @@ Window.as_target G.window
    |> ignore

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

  let scroll_to_item ?(behavior = `Smooth) key =
    let selector = Printf.sprintf "#thumb-%s" key in
    let thumb = El.select_one_exn ~selector () in
    El.scroll_into_view ~align_v:`Center ~behavior thumb

  let lightbox_is_opened =
    let v = ref false in
    Photoswipe.Lightbox.on Bind_events ~f:(fun () -> v := true) ps_lightbox;
    Photoswipe.Lightbox.on Close ~f:(fun () -> v := false) ps_lightbox;
    v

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
            let () =
              if !lightbox_is_opened then scroll_to_item ~behavior:`Instant uuid
              else
                let rec f () =
                  scroll_to_item ~behavior:`Instant uuid;
                  Lightbox.off Opening_animation_end ~f ps_lightbox
                in
                Lightbox.on Opening_animation_end ~f ps_lightbox
            in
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
           Photoswipe.Lightbox.load_and_open ps_lightbox id
             (gallery_container ())
           |> Lwt.map (fun () -> if open_sidebar then show_sidebar ())
           |> ignore)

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
    let s =
      Lwd_seq.map
        (fun comment ->
          let thumb_click_action ~item_uuid =
            set_item_uuid_uri item_uuid ();
            open_item_in_url ~open_sidebar:true ()
          in
          let delete_action ~comment_uuid =
            Comments.delete_comment comment_uuid
          in
          Client_js.Parts.render_comment ~thumb_click_action ~delete_action
            comment)
        Comments.live_comments
    in
    Elwd.div ~at:[ `P (At.id (j "last-comments")) ] [ `S (Lwd_seq.lift s) ]

  (* Live comment list on main album view *)
  let () =
    let last_comments = Lwd.observe @@ last_comments in
    let on_invalidate _ =
      ignore @@ G.request_animation_frame
      @@ fun _ -> ignore @@ Lwd.quick_sample last_comments
    in
    El.replace_children last_comments_container
      [| El.to_jv (Lwd.quick_sample last_comments) |];
    Lwd.set_on_invalidate last_comments on_invalidate

  (* Live ws status indicator *)
  let () =
    let rendered =
      let ats =
        Lwd.map (Lwd.get Comments.ws_status) ~f:(function
          | `Connected ->
              Lwd_seq.of_list
                [
                  At.class' (j "connected");
                  At.title (j "Live comments enabled");
                ]
          | `Disconnected ->
              Lwd_seq.of_list
                [
                  At.class' (j "disconnected");
                  At.title (j "Connection lost, try refreshing the page");
                ])
      in

      Elwd.div ~at:[ `S ats ] [ `P (El.nbsp ()) ]
    in
    let ws_status = Lwd.observe @@ rendered in
    let on_invalidate _ =
      ignore @@ G.request_animation_frame
      @@ fun _ -> ignore @@ Lwd.quick_sample ws_status
    in
    El.replace_children ws_status_indicator
      [| El.to_jv (Lwd.quick_sample ws_status) |];
    Lwd.set_on_invalidate ws_status on_invalidate

  (* Start listening to events and initialize photoswipe *)
  let () =
    populate_gallery !current_slides_data;
    on_content_activate ();
    on_item_link_click ();
    on_bind_events ();
    back_button_handling ();
    Photoswipe.Lightbox.init ps_lightbox

  (* Open the item indicated in the url when loading the page *)
  let () = open_item_in_url ~open_sidebar:false ()
end

let _ =
  let open Ev in
  listen dom_content_loaded
    (fun _ ->
      let module _ = On_load () in
      ())
    (Window.as_target G.window)
