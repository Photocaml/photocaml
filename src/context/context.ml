type t = {
  config : Config.t;
  server : Vif.Server.t;
  sql_pool :
    ((module Caqti_miou.CONNECTION), Caqti_error.connect) Caqti_miou_unix.Pool.t;
  session : Types.Session.t;
}

let make config server sql_pool session = { config; server; sql_pool; session }
let config t = t.config
let server t = t.server

let wrap_sql sql_pool f =
  let f db =
    match f db with Ok v -> Ok (Ok v) | Error err -> Ok (Error err)
  in
  match Caqti_miou_unix.Pool.use f sql_pool with
  | Ok (Ok v) -> Ok v
  | Error (#Caqti_error.connect as err) ->
      Fmt.failwith "Could not connect to the database: %a" Caqti_error.pp err
  | Ok (Error err) -> Error err

let sql t f = wrap_sql t.sql_pool f
let session t = t.session
