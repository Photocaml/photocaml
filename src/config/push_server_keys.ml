open Mirage_crypto_ec.P256

let keys = Lazy.from_fun Dsa.generate

let public () =
  Lazy.force keys |> snd |> Dsa.pub_to_octets |> Base64.encode_string
