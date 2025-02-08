let init ?seed () =
  match seed with
  | None -> Mirage_crypto_rng_unix.use_default ()
  | Some seed ->
      Mirage_crypto_rng.create ~seed (module Mirage_crypto_rng.Fortuna)
      |> Mirage_crypto_rng.set_default_generator

let new_random_uuid_v4 () =
  let random = String.to_bytes (Mirage_crypto_rng.generate 16) in
  Uuidm.(v4 random |> to_string ~upper:true)
