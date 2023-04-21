open Brr
open Bindings
open Common
open Html_utils

module Comments_source (S : sig
  val share_key : string
end) =
struct
  module Comment = Messages.Comment

  let comments = ref @@ Fut.ok []
  let subscribers = ref []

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
    let url = Format.sprintf "/api/share/%s/comments" S.share_key in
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

  let with_comment_refresh f =
    let open Fut.Result_syntax in
    let open Brr_io.Fetch in
    let+ res = f in
    if Response.ok res then ignore @@ fetch_comments ();
    res

  let post_comment form_data =
    let open Brr_io in
    let open Fut.Result_syntax in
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
    with_comment_refresh @@ Fetch.url ~init url

  let delete_comment id =
    let open Brr_io in
    let open Fut.Result_syntax in
    let url = Format.sprintf "/api/comment/delete/%i" @@ id in
    let init = Fetch.Request.init ~method':(Jstr.v "DELETE") () in
    with_comment_refresh @@ Fetch.url ~init @@ Jstr.v url

  let filter_for_item ?(comments = !comments) key =
    let open Fut.Result_syntax in
    let+ comments = comments in
    List.filter comments ~f:(fun { Comment.item_key; _ } ->
        String.equal item_key key)

  let of_item key = filter_for_item key
  let () = ignore @@ fetch_comments ()
end

module On_load () = struct
  let body = G.document |> Document.body
  let clipboard = G.navigator |> Brr_io.Clipboard.of_navigator
  let share_btn = El.select_one_exn ~selector:"#share_btn" ()

  let share_key =
    El.at (Jstr.v "data-share-key") body
    |> Option.get_exn_or "" |> Jstr.to_string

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
    let url = Format.sprintf "%s/share/%s" base share_key in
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
    (* todo: that seems a bit too much^^ *)
    El.global_jv "slides_data" |> Jv.to_jstr |> Base64.decode |> Result.get_exn
    |> Base64.data_utf_8_to_jstr |> Result.get_exn |> Jstr.to_string
    |> Messages.Image.decode_multi_exn |> Array.of_list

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

  let set_fragment ?(fragment = Jstr.v "") () =
    let uri = Window.get_location G.window |> Uri.with_uri ~fragment in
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
  end)

  module Sidebar = Sidebar_js.On_load (Comments)

  (* When slide change *)
  let on_content_activate () =
    let open Photoswipe in
    Lightbox.on Content_activate
      ~f:(fun content ->
        let key =
          let open Option in
          Slide.(Content.data content |> Data.element)
          >>= El.at (Jstr.v "data-img-key")
        in
        let open Fut.Result_syntax in
        Option.iter
          (fun fragment ->
            (* todo "set_item should fetch comment"*)
            ignore @@ Sidebar.change_current_item (Jstr.to_string fragment);
            (* ignore @@ set_comments_for_item (Jstr.to_string fragment); *)
            set_fragment ~fragment ())
          key)
      ps_lightbox;
    Lightbox.on Destroy ~f:set_fragment ps_lightbox

  let open_item key =
    Array.find_idx !current_slides_data ~f:(fun img ->
        String.equal img.Messages.Image.key key)
    |> Option.iter (fun (id, _) ->
           Console.log [ (id, key) ];
           Photoswipe.Lightbox.load_and_open ps_lightbox id gallery_container)

  let scroll_to_item key =
    let selector = Format.sprintf "#thumb-%s" key in
    let thumb = El.select_one_exn ~selector () in
    El.scroll_into_view thumb

  let open_item_in_fragment () =
    (* Only if nothing is already being shown *)
    if
      (not (Photoswipe.Lightbox.should_open ps_lightbox))
      && Option.is_none (Photoswipe.Lightbox.pswp ps_lightbox)
    then
      let fragment =
        Window.get_location G.window |> Uri.fragment |> Jstr.to_string
      in
      if not (String.is_empty fragment) then (
        scroll_to_item fragment;
        open_item fragment)

  (* Watch url changes to open correct items *)
  let on_popstate () =
    let open Ev in
    Ev.listen Brr.Window.History.Ev.popstate
      (fun _ -> open_item_in_fragment ())
      (Window.as_target G.window)

  (* Start listening to events and initialize photoswipe *)
  let () =
    on_content_activate ();
    ignore @@ on_popstate ();
    Photoswipe.Lightbox.init ps_lightbox

  (* Open the item indicated in the url when loading the page *)
  let () = open_item_in_fragment ()
end

let _ =
  let open Ev in
  listen dom_content_loaded
    (fun _ ->
      let module _ = Main () in
      ())
    (Window.as_target G.window)
