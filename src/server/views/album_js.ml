open Brr

let body = G.document |> Document.body
let clipboard = G.navigator |> Brr_io.Clipboard.of_navigator
let share_btn = Bindings.El.select_one_exn ~selector:"#share_btn" ()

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

(* Initialize the dropdown handlers *)
let () =
  Components.Icons_dropdown_js.initialize Components_defs.sort_select
    ~callback:(fun { id; _ } -> Console.log [ id ])
