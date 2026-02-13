open Flux

let src = Logs.Src.create "photocaml.process_queue"

type task = Initial_processing of int
type action = unit -> unit

let current : (task, unit) Hashtbl.t = Hashtbl.create 64
let queue : (action, action option) Bqueue.t = Bqueue.(create with_close 10)

let push task f =
  let f () =
    let finally () =
      Hashtbl.remove current task;
      Logs.info ~src (fun l -> l "%i tasks remaining" (Hashtbl.length current))
    in
    try
      f ();
      finally ()
    with exn ->
      Logs.info ~src (fun l -> l "Task failed: %s%!" (Printexc.to_string exn));
      finally ()
  in
  let run () =
    let promise = f () in
    Hashtbl.add current task ();
    promise
  in
  Bqueue.put queue run

let stream = Stream.from (Source.bqueue queue)

let run_queue () =
  Bqueue.close queue;
  Stream.each ~parallel:true (fun f -> f ()) stream
