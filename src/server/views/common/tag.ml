open Tyxml.Html

let with_classes base_classes ?(classes = [])
    ?(a : [< Html_types.common ] attrib list_wrap = []) () =
  a_class (List.rev_append base_classes classes) :: a

let div_with_classes base_classes ?(classes = [])
    ?(a : [< Html_types.common ] attrib list_wrap = []) =
  let a = a_class (List.rev_append base_classes classes) :: a in
  div ~a

let block ?c ?a l = div_with_classes [ "block" ] ?classes:c ?a l
let box ?c ?a l = div_with_classes [ "box" ] ?classes:c ?a l
let columns ?c ?a l = div_with_classes [ "columns" ] ?classes:c ?a l
let column ?c ?a l = div_with_classes [ "column" ] ?classes:c ?a l
let panel ?c ?a l = div_with_classes [ "panel" ] ?classes:c ?a l

let section ?c ?a l =
  let a = with_classes [ "section" ] ?classes:c ?a () in
  section ~a l

module Meta = struct
  let og ~name content =
    let property = Format.sprintf "og:%s" name in
    meta ~a:[ a_property property; a_content content ] ()

  let og_image ~src ~height ~width =
    [
      og ~name:"image" src;
      og ~name:"image:width" (string_of_int width);
      og ~name:"image:height" (string_of_int height);
    ]
end
