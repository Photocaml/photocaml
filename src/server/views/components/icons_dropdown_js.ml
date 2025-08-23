open Icons_dropdown

let initialize t ~(callback : choice -> unit Fut.t) =
  let open Brr in
  let selector = Printf.sprintf "#drop-%s .icon" t.name in
  let span_icon = Bindings.El.select_one_exn ~selector () in
  let selector = Printf.sprintf "#drop-%s .dropdown-item" t.name in
  El.fold_find_by_selector
    (fun el () ->
      let choice_id =
        El.at (Jstr.v "data-id") el
        |> Option.get_exn_or "No data-id"
        |> Jstr.to_string
      in
      let choice =
        List.find t.choices ~f:(fun { id; _ } -> String.equal id choice_id)
      in
      ignore
        Ev.(
          listen click (fun _e ->
              let html =
                let src = Printf.sprintf "/static/icons/%s.svg" choice.icon in
                Printf.sprintf "<img src=%S alt=%S>" src choice.icon
              in
              let open Fut.Syntax in
              (let+ () = callback choice in
               Bindings.El.set_inner_html span_icon html)
              |> ignore)
          @@ El.as_target el))
    (Jstr.of_string selector) ()
