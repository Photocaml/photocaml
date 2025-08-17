(* mirage crypto is not compatible with mirage crypto  *)

include ContainersLabels

let () = Hashtbl.randomize ()

module String = struct
  include String
  module Map : Map.S with type key = string = Map.Make (String)
  module Set : Set.S with type elt = string = Set.Make (String)
end

module Int_map = Map.Make (Int)

module Hashtbl = struct
  include Hashtbl

  let pop t k =
    match Hashtbl.find_opt t k with
    | None -> None
    | Some v ->
        Hashtbl.remove t k;
        Some v

  let pop_exn t k =
    let v = Hashtbl.find t k in
    Hashtbl.remove t k;
    v
end
