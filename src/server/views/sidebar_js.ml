open Brr
open Bindings
open Common
module Comment = Messages.Comment

module On_load (Comment_source : sig
  val share_key : string
  val of_item : string -> (Messages.Comment.t list, Jv.Error.t) Fut.result
  val post_comment : Uri.Params.t -> Brr_io.Fetch.Response.t Fut.or_error
  val delete_comment : string -> Brr_io.Fetch.Response.t Fut.or_error
  val subscribe : f:(Messages.Comment.t list -> unit) -> unit
  val item_live_comments : item_uuid:string -> Comment.t Lwd_seq.t Lwd.t
end) =
struct
  let sidebar = El.select_one_exn ~selector:"#sidebar" ()
  let form = El.select_one_exn ~selector:"#f_comment_post" ()
  let form_textarea = El.select_one_exn ~selector:"#f_body" ()
  let form_submit_btn = El.select_one_exn ~selector:"#f_submit" ()
  let comments = El.select_one_exn ~selector:"#item_comments_container" ()
  let current_item_key = ref None

  module Alerts = struct
    let alerts_container = El.select_one_exn ~selector:"#alerts" ()

    let alert_template =
      El.(select_one_exn ~selector:"#t_alert" () |> template_content)

    let reset () = Bindings.El.replace_children alerts_container [||]

    let add message =
      let root = Bindings.El.clone_node alert_template in
      let body = Bindings.El.select_one_exn ~root ~selector:".alert-body" () in
      Bindings.El.set_inner_html body message;
      El.append_children alerts_container [ root ]
  end

  let bind_delete_button elt () =
    let delete _ev =
      let comment_id =
        El.user_data elt "delete-id"
        |> Option.get_exn_or "Unable to get comment id for deletion."
      in
      ignore @@ Comment_source.delete_comment comment_id
    in
    ignore @@ Ev.(listen click delete @@ El.as_target elt)

  let bind_delete_buttons ~root =
    let selector = Jstr.v "[data-delete-id]" in
    El.fold_find_by_selector bind_delete_button ~root selector ()

  let live_comments _ = ignore Comment_source.item_live_comments

  let show_comments coms =
    Console.log [ "Show comment"; coms ];
    let for_item item =
      let item_comments =
        List.filter coms ~f:(fun { Messages.Comment.item_uuid; _ } ->
            String.equal item_uuid item)
      in
      let html = List.map ~f:Fragment.comment item_comments in
      let html =
        Format.sprintf "%a" (Tyxml.Html.pp_elt ()) (Tyxml.Html.div html)
      in
      El.set_inner_html comments html;
      bind_delete_buttons ~root:comments
    in
    Option.iter for_item !current_item_key

  let set_comments_for_item item_uuid =
    let open Fut.Result_syntax in
    let+ coms = Comment_source.of_item item_uuid in
    show_comments coms

  (** Changes active item and fetch comments *)
  let change_current_item key =
    current_item_key := Some key;
    set_comments_for_item key

  let get_form () =
    let item_key = Option.get_exn_or "Item not defined" !current_item_key in
    let form = Form_data.make form in
    Form_data.append form ~name:"f_album_key" "";
    Form_data.append form ~name:"f_image_key" item_key;
    Form_data.append form ~name:"f_share_key" Comment_source.share_key;
    (* TODO validate form *)
    Uri.Params.of_obj form

  let reset_form () = El.set_prop El.Prop.value Jstr.empty form_textarea

  let form_submit () =
    let open Brr_io in
    let open Fut.Result_syntax in
    let data = get_form () in
    let+ response = Comment_source.post_comment data in
    (* TODO handle errors *)
    if Fetch.Response.ok response then reset_form () (* fetch_comments ()) *)
    else
      let message =
        Format.sprintf "Error: %i %s"
          (Fetch.Response.status response)
          (Fetch.Response.status_text response |> Jstr.to_string)
      in
      Alerts.add message;
      Console.log [ message ]

  let delete_action id =
    let open Fut.Result_syntax in
    let+ _response = Comment_source.delete_comment id in
    ()

  (* Bind the submit button *)
  let _ =
    Ev.(
      listen click (fun _ ->
          Alerts.reset ();
          form_submit () |> ignore)
      @@ El.as_target form_submit_btn)

  (* We need to stop some event from propagating since Photoswipe is quite
     aggressive in keeping focus *)
  let _ =
    let open Ev in
    listen focusin (fun e -> Ev.stop_propagation e) @@ El.as_target sidebar

  (* Subscribe to comments *)
  let () = Comment_source.subscribe ~f:show_comments
end
