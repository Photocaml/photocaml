open Brr
open Brr_io
open Messages

let body = G.document |> Document.body

let form =
  Document.find_el_by_id G.document (Jstr.v "f_comment_post")
  |> Option.get_exn_or "Form element not found"

let form_textarea = Bindings.El.select_one_exn ~selector:"#f_body" ()

let form_submit =
  Document.find_el_by_id G.document (Jstr.v "f_submit")
  |> Option.get_exn_or "Form submit element not found"

let comments_container =
  Document.find_el_by_id G.document (Jstr.v "comments")
  |> Option.get_exn_or "Comments container not found"

let comment_template =
  Document.find_el_by_id G.document (Jstr.v "t_comment")
  |> Option.map Bindings.El.template_content
  |> Option.get_exn_or "Template for comments not found"

let alerts_container = Bindings.El.select_one_exn ~selector:"#alerts" ()

let alert_template =
  Bindings.El.select_one_exn ~selector:"#t_alert" ()
  |> Bindings.El.template_content

let item_key () =
  El.at (Jstr.v "data-item-key") body |> Option.get_exn_or "" |> Jstr.to_string

let empty_textarea () = El.set_prop El.Prop.value Jstr.empty form_textarea

let show_alert message =
  let root = Bindings.El.clone_node alert_template in
  let body = Bindings.El.select_one_exn ~root ~selector:".alert-body" () in
  Bindings.El.set_inner_html body message;
  Console.log [ root ];
  Console.log [ alerts_container ];
  Console.log [ Jv.get Jv.global "document" ];
  El.append_children alerts_container [ root ]

let reset_alerts () = Bindings.El.replace_children alerts_container [||]

let rec fetch_comments () =
  let open Fut.Result_syntax in
  Console.log [ "Fetching comments" ];
  let url = Format.sprintf "/api/comments/%s" @@ item_key () in
  let* response = Fetch.url @@ Jstr.v url in
  let+ json = Fetch.Response.as_body response |> Fetch.Body.text in
  let messages : Comment.t list =
    json |> Jstr.to_string |> Comment.decode_multi_exn
  in
  Bindings.El.replace_children comments_container [||];
  List.iter ~f:show_comment messages

and show_comment (comment : Comment.t) =
  let root = Bindings.El.clone_node comment_template in
  let username = Bindings.El.select_one_exn ~root ~selector:".username" () in
  let txt = Bindings.El.select_one_exn ~root ~selector:".comment_text" () in
  if comment.editor then (
    let delete = Bindings.El.select_one_exn ~root ~selector:".delete" () in
    Bindings.(
      let class_list = El.class_list delete in
      DOM_token_list.add class_list (Jv.of_string "enabled"));
    Ev.(
      listen click (fun _ -> delete_comment comment.id |> ignore)
      @@ El.as_target delete)
    |> ignore);
  Bindings.El.set_inner_html username comment.username;
  Bindings.El.set_inner_html txt comment.text;
  El.append_children comments_container [ root ]

and delete_comment id =
  let open Fut.Result_syntax in
  Console.log [ "Deleting comment"; id ];
  let url = Format.sprintf "/api/comment/delete/%i" @@ id in
  let init = Fetch.Request.init ~method':(Jstr.v "DELETE") () in
  let+ response = Fetch.url ~init @@ Jstr.v url in
  if Fetch.Response.ok response then fetch_comments () |> ignore
  else
    let message =
      Format.sprintf "Error: %i %s"
        (Fetch.Response.status response)
        (Fetch.Response.status_text response |> Jstr.to_string)
    in
    reset_alerts ();
    show_alert message

let post_comment () =
  let open Bindings in
  let open Fut.Result_syntax in
  let url = Jstr.v "/api/comment/post" in
  let form = Form_data.make form in
  Form_data.append form ~name:"f_image_key" @@ item_key ();

  (* TODO validate form *)
  let body = Uri.Params.of_obj form |> Fetch.Body.of_uri_params in
  let init =
    Fetch.Request.init ~body ~method':(Jstr.v "POST")
      ~headers:
        (Fetch.Headers.of_assoc
           [
             (Jstr.v "Content-Type", Jstr.v "application/x-www-form-urlencoded");
           ])
      ()
  in
  let+ response = Fetch.url ~init url in
  (* todo handle errors *)
  if Fetch.Response.ok response then (
    empty_textarea ();
    fetch_comments ())
  else
    let message =
      Format.sprintf "Error: %i %s"
        (Fetch.Response.status response)
        (Fetch.Response.status_text response |> Jstr.to_string)
    in
    show_alert message;
    Fut.ok @@ Console.log [ message ]

let _ =
  Ev.(
    listen click (fun _ ->
        reset_alerts ();
        post_comment () |> ignore)
    @@ El.as_target form_submit)

let () = fetch_comments () |> ignore
