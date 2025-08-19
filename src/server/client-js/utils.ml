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
