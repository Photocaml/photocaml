let () = Mirage_crypto_rng_lwt.initialize (module Mirage_crypto_rng.Fortuna)

let new_random_uuid_v4 () =
  let random = Mirage_crypto_rng.generate 16 in
  Uuidm.(v4 (Cstruct.to_bytes random) |> to_string ~upper:true)
