open Brr
open Bindings
open Common.Html_utils

module Comments = struct
  open Brr_io
  open Messages

  let rec fetch () =
    let open Fut.Result_syntax in
    Console.log [ "Fetching comments" ];
    let url =
      Format.sprintf "/api/comments/%s" "44E7005B-9E4B-469C-82F1-16E943062BE0"
    in
    let* response = Fetch.url @@ Jstr.v url in
    let+ json = Fetch.Response.as_body response |> Fetch.Body.text in
    let messages : Comment.t list =
      json |> Jstr.to_string |> Comment.decode_multi_exn
    in
    messages

  let show_comments elt =
    let open Fut.Result_syntax in
    let+ messages = fetch () in

    let html = List.map ~f:Fragment.comment messages in
    let html =
      Format.sprintf "%a" (Tyxml.Html.pp_elt ()) (Tyxml.Html.div html)
    in
    El.set_inner_html elt html
end

module On_load () = struct
  let sidebar = El.select_one_exn ~selector:"#sidebar" ()
  let comments = El.select_one_exn ~selector:"#item_comments_container" ()
  let update_comments () = Comments.show_comments comments
  let () = update_comments () |> ignore

  (* We need to stop some event from propagating since Photoswipe is quite
     aggressive in keeping focus *)
  let _ =
    let open Ev in
    listen focusin (fun e -> Ev.stop_propagation e) @@ El.as_target sidebar
end
