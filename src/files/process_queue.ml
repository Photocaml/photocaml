let src = Logs.Src.create "photocaml.process_queue"

type task = Initial_processing of int
type action = unit -> unit Lwt.t

let current : (task, unit Lwt.t) Hashtbl.t = Hashtbl.create 64

let (queue, push) : action Lwt_stream.t * (action option -> unit) =
  Lwt_stream.create ()

let push task f =
  let promise, resolver = Lwt.wait () in
  Hashtbl.add current task promise;
  let f () =
    let open Lwt.Syntax in
    let then_ () =
      Hashtbl.remove current task;
      Logs.info ~src (fun l -> l "%i tasks remaining" (Hashtbl.length current));
      Lwt.wakeup_later resolver ();
      Lwt.return ()
    in
    try%lwt
      let* () = f () in
      then_ ()
    with exn ->
      Logs.info ~src (fun l -> l "Task failed: %s%!" (Printexc.to_string exn));
      then_ ()
  in
  push (Some f)

let max_concurrency =
  (* TODO is that reasonnable ? *)
  Domain.recommended_domain_count ()

let queue = Lwt_stream.iter_n ~max_concurrency (fun f -> f ()) queue
(* TODO should we wait for this at some point ? Before closing the server ? *)
(* Does closing the stream allows for the iteration to finish ? *)

let wait_for_current () =
  Hashtbl.values_list current |> Lwt.all |> Lwt.map ignore
