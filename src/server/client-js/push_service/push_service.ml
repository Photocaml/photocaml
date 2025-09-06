open Brr
open! Brr_webworkers.Service_worker
open! Client_js

let self = Jv.get Jv.global "self"

let _ =
  Ev.listen Push_api.Ev.push
    (fun ev -> Console.log ["PUSH"; ev])
    (El.as_target (El.of_jv self))
  |> ignore
