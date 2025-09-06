open Brr

let j = Jstr.v
let c s = At.class' (j s)
let pc s = `P (At.class' (j s))
let rc s = `R (Lwd.map s ~f:(fun s -> At.class' (j s)))
let pid id = `P (At.id (j id))
let p v = `P v
let r v = `R v
let s v = `S v
let user_data key value = At.v (j (Printf.sprintf "data-%s" key)) (j value)

let b64_to_bytes v =
  let open Result in
  let* data = Base64.decode v in
  let+ bstring = Base64.data_to_binary_jstr data |> Tarray.of_binary_jstr in
  Tarray.buffer bstring

let bytes_to_b64 b =
  Tarray.(of_buffer Uint8) b
  |> Tarray.to_binary_jstr |> Base64.data_of_binary_jstr |> Base64.encode
