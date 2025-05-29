open Model

let create ~(config : Config.t) request =
  Session.handle_with_user_if_authorized request (Model.Rights.Albums `Edit)
  @@ fun (Registered_user account) ->
  match%lwt Dream.form request with
  | `Ok [ ("f_album_name", name) ] -> (
      let description = "" in
      let owner = account.id in
      let deterministic = Option.is_some config.seed in
      let uuid = Utils.Uuid.new_random_uuid_v7 ~deterministic () in
      match%lwt
        Dream.sql request (Album.insert ~uuid ~name ~owner ~description)
      with
      | Ok { uuid; _ } ->
          let album_route = Format.sprintf "/album/%s" uuid in
          Dream.redirect ~status:`See_Other request album_route
      | Error _ -> Dream.empty `Bad_Request)
  | _ -> Dream.empty `Bad_Request
