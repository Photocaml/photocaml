type action = unit -> unit Lwt.t

let current : (string, unit Lwt.t) Hashtbl.t = Hashtbl.create 64

let (queue, push) : action Lwt_stream.t * (action option -> unit) =
  Lwt_stream.create ()

let push uuid f =
  let key = Uuidm.to_binary_string uuid in
  let promise, resolver = Lwt.wait () in
  Hashtbl.add current key promise;
  let f () =
    let open Lwt.Syntax in
    let+ () = f () in
    Hashtbl.remove current key;
    Lwt.wakeup_later resolver ()
  in
  push (Some f)

let max_concurrency =
  (* TODO is that reasonnable ? *)
  Domain.recommended_domain_count ()

let queue = Lwt_stream.iter_n ~max_concurrency (fun f -> f ()) queue
(* TODO should we wait for this at some point ? Before closing the server ? *)
