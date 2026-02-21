open Flux

let src = Logs.Src.create "photocaml.process_queue"

type task = Initial_processing of int
type action = unit -> unit

let current : (task, unit Miou.Computation.t) Hashtbl.t = Hashtbl.create 64
let queue : (action, action option) Bqueue.t = Bqueue.(create with_close 10)

let push task f =
  let run () =
    let computation = Miou.Computation.create () in
    let finally ~cancelled:_ =
      ignore @@ Miou.Computation.try_return computation ();
      Hashtbl.remove current task;
      Logs.info ~src (fun l -> l "%i tasks remaining" (Hashtbl.length current))
    in
    Hashtbl.add current task computation;
    Miou.protect ~on_cancellation:Fun.id ~finally f
  in
  Bqueue.put queue run

let stream = Stream.from (Source.bqueue queue)

let run_queue () =
  Bqueue.close queue;
  Stream.each ~parallel:true (fun f -> f ()) stream
