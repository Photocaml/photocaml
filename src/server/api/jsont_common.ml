module Uuidm = struct
  include Uuidm

  let jsont =
    let dec v = Uuidm.of_string v |> Option.get_exn_or "Bad uuid" in
    Jsont.(map ~enc:Uuidm.to_string string ~dec)
end
