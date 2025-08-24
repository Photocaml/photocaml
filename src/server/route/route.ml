(* TODO rename and refactor: we want route construction to only rely on Std_js *)

(* The to_path function is copied from Dream *)
let iri_safe_octets = String.init 128 ~f:(fun i -> Char.chr (i + 128))
let iri_generic = `Custom (`Generic, iri_safe_octets, "")

let to_percent_encoded ?(international = true) string =
  let component = if international then iri_generic else `Generic in
  Uri.pct_encode ~component string

let to_path ?(relative = false) ?(international = true) components =
  let rec filter_empty_components = function
    | "" :: (_ :: _ as path) -> filter_empty_components path
    | component :: path -> component :: filter_empty_components path
    | [] -> []
  in
  let components = filter_empty_components components in

  let components =
    match (relative, components) with
    | false, [] -> [ ""; "" ]
    | false, _ -> "" :: components
    | true, _ -> components
  in

  components
  |> List.map ~f:(to_percent_encoded ~international)
  |> String.concat ~sep:"/"

let item_l uuid variant = [ "store"; uuid; variant ]
let item uuid variant = to_path (item_l uuid variant)

let share_item ~share_key uuid variant =
  to_path [ "share"; share_key; uuid; variant ]
