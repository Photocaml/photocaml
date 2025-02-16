module type Schema = sig
  val migrations : Migration.t Int_map.t
end

module type Table = sig
  module Schema : Schema
end
