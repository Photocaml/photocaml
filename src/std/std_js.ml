(* mirage crypto is not compatible with mirage crypto  *)

include ContainersLabels

module String = struct
  include String
  module Map' : Map.S with type key = string = Map.Make (String)

  module Map = struct
    include Map'
  end
end
