module type Table = sig
  module Schema : sig
    val migrations : Migration.t Int_map.t
  end
end

module Make (Tables : sig
  val tables : (module Table) list
end) =
struct
  let add_migration ~(to_ : string list Migration.Staged.t) (m : Migration.t) =
    Migration.Staged.fold
      (fun stage query acc ->
        let current_stage = Migration.Staged.get_or stage acc ~default:[] in
        Migration.Staged.add stage (query :: current_stage) acc)
      m to_

  let migrations : string list Migration.Staged.t Int_map.t =
    List.fold_left ~init:Int_map.empty Tables.tables
      ~f:(fun acc (module T : Table) ->
        Int_map.fold
          (fun version migration acc ->
            let current_migration =
              Int_map.get_or version acc ~default:Migration.Staged.empty
            in
            let migration = add_migration migration ~to_:current_migration in
            Int_map.add version migration acc)
          T.Schema.migrations acc)

  let version = 3
  let () = assert (Int_map.cardinal migrations = version)
end

module Migration_table = struct
  module Schema = struct
    let table =
      {| CREATE TABLE migration
        (id INT NOT NULL PRIMARY KEY CHECK(id = 0),
         schema_version INT ) |}

    let version_1 = {| INSERT INTO migration VALUES ( 0, 1 ) |}

    let update_version i =
      Format.sprintf {| UPDATE migration SET schema_version = %i WHERE id = 0 |}
        i

    let migrations =
      Int_map.(
        empty
        |> add 0 Migration.Builder.(empty >> table >> version_1)
        |> add 1 Migration.Builder.(empty >> update_version 2)
        |> add 2 Migration.Builder.(empty >> update_version 3))
  end

  module Q = struct
    open Caqti_request.Infix
    open Caqti_type.Std

    let current_version =
      (unit ->! int) @@ {| SELECT schema_version FROM migration LIMIT 1 |}
  end
end

module T = Make (struct
  let tables : (module Table) list =
    [
      (module Migration_table);
      (module Session);
      (module Account);
      (module Image);
      (module Album);
      (module Images_of_album);
      (module Share);
      (module Comment);
      (module Tag);
    ]
end)

include T
module Q = Migration_table.Q
