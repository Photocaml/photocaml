open Brr

let j = Jstr.v
let c s = At.class' (j s)
let pc s = `P (At.class' (j s))
let rc s = `R (Lwd.map s ~f:(fun s -> At.class' (j s)))
let p v = `P v
let r v = `R v
let s v = `S v
