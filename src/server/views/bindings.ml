open Brr

module El = struct
  let template_content elt = Jv.get (El.to_jv elt) "content" |> El.of_jv

  let clone_node ?(deep = true) elt =
    Jv.call (El.to_jv elt) "cloneNode" [| Jv.of_bool deep |] |> El.of_jv

  let replace_children t children =
    Jv.call (El.to_jv t) "replaceChildren" children |> ignore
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
