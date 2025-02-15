type anon = { id : string; username : string }
type id = Anonymous of anon | Registered of Account.t
type t = { id : id }

let username = function
  | Anonymous { username; _ } | Registered { username; _ } -> username

let encode t = Marshal.to_string t []
let decode s : t = Marshal.from_string s 0
let field : id Dream.field = Dream.new_field ~name:"user" ()
