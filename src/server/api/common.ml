let get_token ~config:_ request =
  Dream.empty
    ~headers:[ ("X-CSRF-Token", Dream.csrf_token ~valid_for:1800. request) ]
    `OK
