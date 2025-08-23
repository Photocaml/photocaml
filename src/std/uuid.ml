let g = ref None

let init ?seed () =
  match seed with
  | None ->
      (* The generator might already have been initialized by Dream. *)
      begin
        try ignore (Mirage_crypto_rng.default_generator ())
        with Mirage_crypto_rng.No_default_generator ->
          Mirage_crypto_rng_unix.use_default ()
      end
  | Some seed ->
      let gen =
        Mirage_crypto_rng.create ~seed (module Mirage_crypto_rng.Fortuna)
      in
      g := Some gen;
      Mirage_crypto_rng.set_default_generator gen

let new_random_uuid_v4 () =
  let random = String.to_bytes (Mirage_crypto_rng.generate ?g:!g 16) in
  Uuidm.(v4 random)

let new_random_uuid_v7 =
  let deter_clock = ref 0L in
  fun ?(deterministic = false) () ->
    let random = String.to_bytes (Mirage_crypto_rng.generate ?g:!g 10) in
    let rand_a (* 16 bit int (2 bytes) *) = Bytes.get_uint16_ne random 0 in
    let rand_b (* 64 bit int (8 bytes) *) = Bytes.get_int64_ne random 2 in
    let time : int64 =
      if deterministic then (
        deter_clock := Int64.add 1L !deter_clock;
        !deter_clock)
      else Int64.of_float (Unix.gettimeofday () *. 1000.)
    in
    Uuidm.v7 ~time_ms:time ~rand_a ~rand_b

let to_string = Uuidm.to_string ~upper:true
let pp = Uuidm.pp' ~upper:true
let hash t = to_string t |> String.hash
let seeded_hash seed t = to_string t |> String.seeded_hash seed
