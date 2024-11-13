module Dream = struct
  include Dream

  let not_found _ = Dream.empty `Not_Found
end
