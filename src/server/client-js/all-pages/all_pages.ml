open Brr
open Bindings
open Client_js.Utils
module Fetch = Brr_io.Fetch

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

module Service_worker = Brr_webworkers.Service_worker

let service_worker = Service_worker.Container.of_navigator Brr.G.navigator

let _register =
  let open Brr_webworkers.Service_worker in
  Container.register service_worker
    ~register_opts:(Container.register_opts ~scope:(j "/") ())
    (j "/static/push_service.bc.js")

let subscribe_ application_server_key pm =
  let open Client_js.Push_api in
  let application_server_key = Tarray.Buffer.to_jv application_server_key in
  Push_manager.subscribe
    ~subscribe_opts:
      (Push_manager.subscribe_opts ~application_server_key
         ~user_visible_only:true ())
    pm

let subscribe () =
  let open Client_js.Push_api in
  let open Fut.Result_syntax in
  let open Brr_webworkers.Service_worker in
  let* reg = Container.ready service_worker in
  let push_manager = push_manager reg in
  let* server_key = Fetch.url (j "/api/app-server-key") in
  let* new_application_server_key =
    Fetch.Response.as_body server_key |> Fetch.Body.text
  in
  let* existing_subscription = Push_manager.get_subscription push_manager in
  match existing_subscription with
  | Some sub ->
      let key' = (Push_subscription.options sub).application_server_key in
      let* old_key = Fut.return (bytes_to_b64 key') in
      if Jstr.equal new_application_server_key old_key then (
        Console.info ["Existing subscription with that server key"; sub];
        Fut.ok sub)
      else (
        Console.info ["Existing subscription with a different key"; sub];
        let* _ = Push_subscription.unsubscribe sub in
        let* new_key = Fut.return (b64_to_bytes new_application_server_key) in
        subscribe_ new_key push_manager)
  | _ ->
      let* new_key = Fut.return (b64_to_bytes new_application_server_key) in
      subscribe_ new_key push_manager

let _ =
  let id = "SUBSCRIBE" in
  let b = El.button ~at:[At.id (j id)] [El.txt' "SUBSCRIBE"] in
  let _ =
    Ev.listen Ev.click
      (fun _ ->
        ignore
        @@
        let open Fut.Syntax in
        let+ result =
          let open Fut.Result_syntax in
          let* perm = Brr_io.Notification.request_permission () in
          if Jstr.equal (j "granted") perm then
            let+ s = subscribe () in
            Console.debug ["New subscription :"; s]
          else
            Fut.error
              (Jv.Error.v
                 (j
                    "The user did not grant the permission to show \
                     notifications."))
        in

        match result with
        | Ok () -> ()
        | Error jv -> Console.error [Jv.Error.message jv])
      (El.as_target b)
  in
  El.prepend_children (Document.body G.document) [b]
