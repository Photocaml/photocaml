type t = { id : int; text : string; username : string; editor : bool }
[@@deriving yojson]

let dummy =
  { id = 0; text = "placeholder"; username = "placeholder"; editor = false }
