type t = {
  key : string;
  enabled : bool;
  anon_comments_enabled : bool;
  anon_comments_locked : bool;
  album : string;
}

let table =
  {|
  CREATE TABLE shares (
    key VARCHAR(255) NOT NULL PRIMARY KEY,
    enabled BOOLEAN DEFAULT true,
    anon_comments_enabled BOOLEAN DEFAULT true,
    anon_comments_locked BOOLEAN DEFAULT false,
    album TEXT) |}

let caqti_type =
  let open Caqti_type.Std in
  let encode
      { key; enabled; anon_comments_enabled; anon_comments_locked; album } =
    Ok (key, enabled, anon_comments_enabled, (anon_comments_locked, album))
  in
  let decode (key, enabled, anon_comments_enabled, (anon_comments_locked, album))
      =
    Ok { key; enabled; anon_comments_enabled; anon_comments_locked; album }
  in
  let rep = tup4 string bool bool (tup2 bool string) in
  custom ~encode ~decode rep

let find_share =
  let open Caqti_request.Infix in
  let open Caqti_type.Std in
  (string ->? caqti_type) @@ "SELECT * FROM shares WHERE key IS ?"
