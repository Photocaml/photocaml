type t = {
  id : int;
  item_key : string;
  text : string;
  username : string;
  editor : bool;
}
[@@deriving yojson]

let dummy =
  {
    id = 0;
    item_key = "";
    text = "placeholder";
    username = "placeholder";
    editor = false;
  }
