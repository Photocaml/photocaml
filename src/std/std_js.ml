(* mirage crypto is not compatible with mirage crypto  *)

include ContainersLabels

let () = Hashtbl.randomize ()

(* These modules are known to be quite detrimental to javascript bundle size. We
   shadow them to enforce their non-usage in client-side code. *)
module Format = struct end
module Printexc = struct end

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

module Base64 = struct
  include Base64

  let to_base64url v =
    String.replace ~sub:"+" ~by:"-" v |> String.replace ~sub:"/" ~by:"_"

  let from_base64url v =
    String.replace ~sub:"-" ~by:"+" v |> String.replace ~sub:"_" ~by:"/"

  let remove_padding v =
    String.chop_suffix ~suf:"=" v |> Option.get_or ~default:v

  let add_padding v = if String.suffix ~suf:"=" v then v else v ^ "="
end
