open Ppx_yojson_conv_lib.Yojson_conv.Primitives

(* TODO we use this simpler type becauser of a limitation of ppx_jsont *)
type kind = Reaction | Text [@@deriving yojson, jsont]

type t = {
  uuid : string;
  item_uuid : string option;
  kind : kind;
  reaction : string;
  text : string;
  username : string;
  editor : bool;
}
[@@deriving yojson, jsont]

let dummy =
  {
    uuid = "6F923D6F-6809-4DF1-8EC1-E2D224106974";
    item_uuid = None;
    kind = Text;
    reaction = "placehodler";
    text = "placeholder";
    username = "placeholder";
    editor = false;
  }
