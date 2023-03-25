open Brr
open Bindings
open Common
open Html_utils

let body = G.document |> Document.body
let clipboard = G.navigator |> Brr_io.Clipboard.of_navigator
let share_btn = El.select_one_exn ~selector:"#share_btn" ()

let share_key =
  El.at (Jstr.v "data-share-key") body |> Option.get_exn_or "" |> Jstr.to_string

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
    listen click (fun _ -> ignore @@ share_action ()) @@ El.as_target share_btn)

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

let () = Photoswipe.Lightbox.init ps_lightbox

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
      Fut.return
      @@
      (populate_gallery slides;
       Photoswipe.Lightbox.init ps_lightbox))
