open Types.Tag
open Schemas.Tag

let tag_item db ~item_id (img_tag : for_item) =
  let open Lwt_result.Syntax in
  (* We reuse tag of the same name already present in the database *)
  let* tag =
    if Option.is_some img_tag.tag.id then Lwt_result.return img_tag.tag
    else find_or_create db ~name:img_tag.tag.name
  in
  let tag = { img_tag with tag } in
  tag_item db ~item_id tag

let make ~name ?score position = { tag = { id = None; name }; score; position }

let of_script_result (s : script_result) =
  let box =
    match s.box with
    | [ x_min; x_max; y_min; y_max ] -> Box { x_min; x_max; y_min; y_max }
    | _ -> raise (Invalid_argument "Not a box")
  in
  make ~name:s.name ~score:s.score box
