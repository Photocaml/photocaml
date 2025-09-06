let get_key _config request =
  Session.handle_with_user_or_unauthorized request (fun _ ->
      Dream.json (Config.public_push_key ()))
