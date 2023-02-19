type id = Anonymous of string
type t = { id : id }

let encode t = Marshal.to_string t []
let decode s : t = Marshal.from_string s 0
