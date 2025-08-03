module Uuidm = struct
  include Uuidm

  let jsont =
    let dec v = Uuidm.of_string v |> Option.get_exn_or "Bad uuid" in
    Jsont.(map ~enc:Utils.Uuid.to_string string ~dec)
end

type update_parameters = { primary_album : Uuidm.t } [@@deriving jsont]
