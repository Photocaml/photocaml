open Brr
open Bindings
open Client_js.Utils

module On_load () = struct
  let burgers = El.find_by_class (j "navbar-burger")

  let on_burgers_click () =
    let set_listener el =
      let burger_target =
        El.user_data el "target"
        |> Option.get_exn_or "A burger with no target ? Come on !"
        |> Jstr.of_string |> El.find_first_by_selector
        |> Option.get_exn_or "A non-existing target ? Come on !"
      in
      let toggle el =
        ignore
        @@ Jv.call (El.class_list el) "toggle" [| Jv.of_string "is-active" |]
      in
      let open Ev in
      listen click (fun _event ->
          toggle el;
          toggle burger_target)
      @@ El.as_target el
      |> ignore
    in
    List.iter ~f:set_listener burgers

  (* Start listening to events*)
  let () = on_burgers_click ()
end

let _ =
  let open Ev in
  listen dom_content_loaded
    (fun _ ->
      let module _ = On_load () in
      ())
    (Window.as_target G.window)
