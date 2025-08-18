open Ppx_yojson_conv_lib.Yojson_conv.Primitives

type t = {
  uuid : string;
  item_uuid : string;
  text : string;
  username : string;
  editor : bool;
}
[@@deriving yojson, jsont]

let dummy =
  {
    uuid = "6F923D6F-6809-4DF1-8EC1-E2D224106974";
    item_uuid = "";
    text = "placeholder";
    username = "placeholder";
    editor = false;
  }
