include Types.User

let is_anonymous t = match t with Anonymous _ -> true | Registered _ -> false
