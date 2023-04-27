type migration = string list array
(** A migration is an array of stages and each stage is composed of a list of
  actions that will be performed together and before the next stage. *)

module type Table = sig
  module Schema : sig
    val migrations : migration array
  end
end

module Make (Tables : sig
  val tables : (module Table) list
end) =
struct
  let merge_migrations mig_1 mig_2 =
    try
      Array.map2
        ~f:(fun m1 m2 ->
          match (m1, m2) with
          | [||], (_ as m) | (_ as m), [||] -> m
          | m1, m2 -> (
              try
                Array.map2
                  ~f:(fun stage_1 stage_2 -> List.append stage_1 stage_2)
                  m1 m2
              with Invalid_argument _ ->
                failwith
                  "Each migrated table should have the same number of \
                   migration stages."))
        mig_1 mig_2
    with Invalid_argument _ ->
      failwith
        "Migrations arrays should cover the same number of versions for every \
         table ."

  let migrations : migration array =
    match Tables.tables with
    | [] -> [||]
    | [ (module T) ] -> T.Schema.migrations
    | (module T) :: tl ->
        let init = T.Schema.migrations in
        List.fold_left ~init
          ~f:(fun acc (module T : Table) ->
            merge_migrations acc T.Schema.migrations)
          tl

  let version = 2
  let () = assert (Array.length migrations = version)
end

module Migration = struct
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
      [| [| [ table; version_1 ] |]; [| [ update_version 2 ] |] |]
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
      (module Migration);
      (module Session);
      (module Image);
      (module Album);
      (module Images_of_album);
      (module Share);
      (module Comment);
      (module Tag);
    ]
end)

include T
module Q = Migration.Q
