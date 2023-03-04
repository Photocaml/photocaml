type anon = { id : string; username : string }
type id = Anonymous of anon
type t = { id : id }

let encode t = Marshal.to_string t []
let decode s : t = Marshal.from_string s 0
