

let () = Mirage_crypto_rng_lwt.initialize  (module Mirage_crypto_rng.Fortuna)


let make_unseeded () = String.to_bytes (Mirage_crypto_rng.generate 16)

let make_seeded =
  let g = Mirage_crypto_rng.create ~seed:"" (module Mirage_crypto_rng.Fortuna) in
  fun () -> String.to_bytes (Mirage_crypto_rng.generate ~g 16)

let new_random_uuid_v4 ?(seeded = false) () =
  let random = if seeded then make_seeded () else make_unseeded () in
  Uuidm.(v4 (random) |> to_string ~upper:true)
