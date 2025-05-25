module Stage = struct
  type t = First | Last | N of int

  let compare a b =
    match (a, b) with
    | First, First | Last, Last -> 0
    | N a, N b -> Int.compare a b
    | First, _ | _, First -> Int.min_int
    | Last, _ | _, Last -> Int.max_int
end

module Staged = Map.Make (Stage)

type step =
  | Query of string
  | Process of
      (Config.t -> Caqti_lwt.connection -> (unit, Caqti_error.t) Lwt_result.t)

type t = step Staged.t
(** A migration [{version; step}] is a list of queries (steps) that should be
    executed to migrate a table of the DB from [version - 1] to [version]. Steps
    are annotated with a [stage] that describe the order in which they should
    occur. Same stage queries ordering is unspecified. *)

let last_stage (t : t) =
  Staged.fold
    (fun stage _ acc -> match stage with N n when n > acc -> n | _ -> acc)
    t min_int

module Builder = struct
  let ( >>? ) t step =
    let stage = Stage.N (last_stage t + 1) in
    Staged.add stage step t

  let ( >>?* ) t queries = List.fold_left ~f:( >>? ) ~init:t queries
  let ( >> ) t query = t >>? Query query
  let ( >>@ ) t query = t >>? Process query
  let ( >>* ) t queries = List.fold_left ~f:( >> ) ~init:t queries
  let ( >= ) t query stage = Staged.add stage (Query query) t
  let empty : t = Staged.empty
end
