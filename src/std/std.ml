include ContainersLabels
module Fpath = Fpath
module Path = Path
module Utils = Utils

module String = struct
  include String
  module Map' : Map.S with type key = string = Map.Make (String)

  module Map = struct
    include Map'
  end
end
