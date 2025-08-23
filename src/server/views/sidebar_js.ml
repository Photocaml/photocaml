open Brr
open Brr_lwd
open Bindings
open! Client_js.Utils
module Comment = Messages.Comment

module On_load (Context : sig
  val page_info : (string, string) Shared.Types.gallery_page_kind
end) (Comment_source : sig
  val post_comment : Uri.Params.t -> Brr_io.Fetch.Response.t Fut.or_error
  val delete_comment : string -> Brr_io.Fetch.Response.t Fut.or_error
  val item_live_comments : item_uuid:string -> Comment.t Lwd_seq.t Lwd.t
end) =
struct
  let sidebar = El.select_one_exn ~selector:"#sidebar" ()
  let form = El.select_one_exn ~selector:"#f_comment_post" ()
  let form_textarea = El.select_one_exn ~selector:"#f_body" ()
  let form_submit_btn = El.select_one_exn ~selector:"#f_submit" ()

  let comments_container () =
    El.select_one_exn ~selector:"#item_comments_container" ()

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

  let live_comments ~item_uuid =
    Comment_source.item_live_comments ~item_uuid
    |> Lwd_seq.map (fun comment ->
           let delete_action ~comment_uuid =
             Comment_source.delete_comment comment_uuid
           in
           Client_js.Parts.render_comment ~delete_action comment)

  let show_comments_for_item item_uuid =
    let live_comments =
      Elwd.div
        ~at:[ `P (At.id (j "item_comments_container")) ]
        [ `S (Lwd_seq.lift (live_comments ~item_uuid)) ]
    in
    let comments = Lwd.observe @@ live_comments in
    let on_invalidate _ =
      ignore @@ G.request_animation_frame
      @@ fun _ -> ignore @@ Lwd.quick_sample comments
    in
    El.insert_siblings `Replace (comments_container ())
      [ Lwd.quick_sample comments ];
    Lwd.set_on_invalidate comments on_invalidate

  (** Changes active item and fetch comments *)
  let change_current_item key =
    current_item_key := Some key;
    show_comments_for_item key

  let get_form () =
    let item_key = Option.get_exn_or "Item not defined" !current_item_key in
    let form = Form_data.make form in
    let album_key, share_key =
      match Context.page_info with
      | Share key -> ("", key)
      | Album key -> (key, "")
    in
    Form_data.append form ~name:"f_album_key" album_key;
    Form_data.append form ~name:"f_image_key" item_key;
    Form_data.append form ~name:"f_share_key" share_key;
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
        Printf.sprintf "Error: %i %s"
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
      listen Brr_io.Form.Ev.submit (fun ev ->
          Ev.prevent_default ev;
          Alerts.reset ();
          form_submit () |> ignore)
      @@ El.as_target form)

  (* We need to stop some event from propagating since Photoswipe is quite
     aggressive in keeping focus *)
  let _ =
    let open Ev in
    listen focusin (fun e -> Ev.stop_propagation e) @@ El.as_target sidebar
end
