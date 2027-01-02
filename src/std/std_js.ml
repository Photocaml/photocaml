(* mirage crypto is not compatible with mirage crypto  *)

include ContainersLabels

let () = Hashtbl.randomize ()

(* These modules are known to be quite detrimental to javascript bundle size. We
   shadow them to enforce their non-usage in client-side code. *)
module Format = struct end
module Printexc = struct end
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

module Set = struct
  include Set

  module type OrderedTypeJsont = sig
    type t

    include OrderedType with type t := t

    val jsont : t Jsont.t
  end

  module type S = sig
    include S

    val jsont : t Jsont.t
  end

  module Make (C : OrderedTypeJsont) = struct
    include Make (C)

    let jsont =
      let enc =
        {
          Jsont.Array.enc =
            (fun f init set ->
              let i = ref (-1) in
              fold
                (fun elt acc ->
                  incr i;
                  f acc !i elt)
                set init);
        }
      in
      Jsont.Array.map ~enc
        ~dec_empty:(fun () -> empty)
        ~dec_add:(fun _ -> add)
        ~dec_finish:(fun _ _ set -> set)
        C.jsont
      |> Jsont.Array.array
  end
end

module String = struct
  include String

  module T = struct
    type nonrec t = t

    let compare = compare
    let jsont = Jsont.string
  end

  module Map : Map.S with type key = string = Map.Make (String)
  module Set : Set.S with type elt = string = Set.Make (T)
end

module Base64url = struct
  open Base64

  let pad = false
  let alphabet = uri_safe_alphabet
  let decode_string = decode ~pad ~alphabet
  let encode_string = encode_string ~pad ~alphabet
end
