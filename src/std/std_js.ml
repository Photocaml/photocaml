(* mirage crypto is not compatible with mirage crypto  *)

include ContainersLabels

let () = Hashtbl.randomize ()

module String = struct
  include String
  module Map : Map.S with type key = string = Map.Make (String)
  module Set : Set.S with type elt = string = Set.Make (String)
end

module Int_map = Map.Make (Int)
