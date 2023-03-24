open Brr

module DOM_token_list = struct
  type t = Jv.t

  let add t jv = Jv.call t "add" [| jv |] |> ignore
end

module El = struct
  include El

  let get_jv elt prop = Jv.get (El.to_jv elt) prop
  let get elt prop = get_jv elt prop |> El.of_jv
  let global_jv prop = Jv.get (Window.to_jv G.window) prop
  let template_content elt = get elt "content"
  let class_list elt : DOM_token_list.t = get_jv elt "classList"

  let clone_node ?(deep = true) elt =
    Jv.call (El.to_jv elt) "cloneNode" [| Jv.of_bool deep |] |> El.of_jv

  let replace_children t children =
    Jv.call (El.to_jv t) "replaceChildren" children |> ignore

  let set_inner_html t html =
    El.set_prop (El.Prop.jstr (Jstr.v "innerHTML")) (Jstr.v html) t

  let select_one_exn ?root ~selector () =
    let msg = Format.sprintf "No element with selector %S" selector in
    El.find_first_by_selector ?root (Jstr.v selector) |> Option.get_exn_or msg
end

module Form_data = struct
  type t = Jv.t

  let make elt : t =
    let c = Jv.get Jv.global "FormData" in
    Jv.new' c [| Brr.El.to_jv elt |]

  let append t ~name value =
    Jv.call t "append" @@ Array.map ~f:Jv.of_string [| name; value |] |> ignore
end

module URL_search_params = struct
  type t = Jv.t

  let make (form_data : Form_data.t) : t =
    let c = Jv.get Jv.global "URLSearchParams" in
    Jv.new' c [| form_data |]
end

module Photoswipe = struct
  module Lightbox = struct
    type t = Jv.t

    let make options : t =
      let c = Jv.get Jv.global "PhotoSwipeLightbox" in
      Jv.new' c [| Brr.El.to_jv options |]

    let init t = Jv.call t "init" [||] |> ignore
  end
end
