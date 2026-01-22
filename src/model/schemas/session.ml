open Types.Session
open Result.Infix

module Schema = struct
  let v1_table =
    {|
    CREATE TABLE dream_session (
      id TEXT PRIMARY KEY,
      label TEXT NOT NULL,
      expires_at REAL NOT NULL,
      payload TEXT NOT NULL) |}

  let v1_type = Caqti_type.Std.(t4 string string float string)

  let migrations =
    Int_map.(empty |> add 0 Migration.Builder.(empty >> v1_table))
end

module Query = struct
  open Caqti_type.Std
  open Caqti_request.Infix

  let caqti_type =
    let encode { id; label; expires_at; payload } =
      let+ payload = Jsont_bytesrw.encode_string payload_jsont payload in
      (id, label, expires_at, payload)
    in
    let decode (id, label, expires_at, payload) =
      let+ payload = Jsont_bytesrw.decode_string payload_jsont payload in
      { id; label; expires_at; payload }
    in
    let rep = Schema.v1_type in
    custom ~encode ~decode rep

  let insert =
    (caqti_type ->. unit) @@ "INSERT INTO dream_session VALUES (?,?,?,?)"

  let select_by_id =
    (string ->! caqti_type) @@ "SELECT * FROM dream_session WHERE id IS ?"

  let update_payload =
    (t2 string string ->. unit)
    @@ "UPDATE dream_session SET payload = $2 WHERE id = $1"

  let delete = (string ->. unit) @@ "DELETE FROM dream_session WHERE id = $1"
end

let insert t (module Db : Caqti_miou.CONNECTION) = Db.exec Query.insert t

let delete_by_id id (module Db : Caqti_miou.CONNECTION) =
  Db.exec Query.delete id

let find_by_id id (module Db : Caqti_miou.CONNECTION) =
  Db.find Query.select_by_id id

let update_payload ~id payload (module Db : Caqti_miou.CONNECTION) =
  let* payload =
    Jsont_bytesrw.encode_string payload_jsont payload
    |> Result.map_err (fun err -> `Jsont err)
  in
  Db.exec Query.update_payload (id, payload)
