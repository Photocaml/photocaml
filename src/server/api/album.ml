open Model

let create request =
  Session.handle_with_user_if_authorized request Model.User.Album_create
  @@ fun (Registered_user account) ->
  match%lwt Dream.form request with
  | `Ok [ ("f_album_name", name) ] -> (
      let description = "" in
      let owner = account.id in
      match%lwt Dream.sql request (Album.insert ~name ~owner ~description) with
      | Ok _ -> Dream.empty `OK
      | Error _ -> Dream.empty `Bad_Request)
  | _ -> Dream.empty `Bad_Request
