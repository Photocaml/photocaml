open Toml

let default = "photocaml.toml"

let v =
  try Parser.(from_filename default |> unsafe)
  with Sys_error _ | Parser.Error _ -> Toml.Types.Table.empty

let base_url = Lenses.(get v (key "base-url" |-- string))
let secret = Lenses.(get v (key "secret" |-- string))
