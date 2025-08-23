let log = Config.sub_log ~level:`Info "photocaml.hermes"

module type Publication_desc = sig
  module Key : Hashtbl.SeededHashedType

  type t

  val name : string
  val load_initial_values : unit -> t list
end

module type Publication = sig
  module Desc : Publication_desc

  type subscription

  val subscribe : Desc.Key.t -> (Desc.t -> unit) -> subscription
  val unsubscribe : subscription -> unit
  val post : Desc.Key.t -> Desc.t -> unit
end

let publications : (string, (module Publication)) Hashtbl.t = Hashtbl.create 8

module Make_publication (Desc : Publication_desc) :
  Publication with module Desc = Desc = struct
  module Pub = struct
    module Desc = Desc

    module H : Hashtbl.SeededS with type key = Desc.Key.t =
      Hashtbl.MakeSeeded (Desc.Key)

    let sub_count = ref 0
    let subscriptions = H.create 64

    type subscription = Desc.Key.t * int

    let subscribe (key : Desc.Key.t) (f : Desc.t -> unit) =
      incr sub_count;
      log.info (fun l -> l "New %S subscriber #%i" Desc.name !sub_count);
      let subscribers =
        match H.find_opt subscriptions key with
        | Some subs -> subs
        | None ->
            let new_subscription = Hashtbl.create 64 in
            H.add subscriptions key new_subscription;
            new_subscription
      in
      Hashtbl.add subscribers !sub_count f;
      (key, !sub_count)

    let unsubscribe (key, id) =
      log.info (fun l ->
          l "Unsubscribe subscriber #%i from  %S" !sub_count Desc.name);
      let empty =
        H.find_opt subscriptions key
        |> Option.map (fun subscribers ->
               if Hashtbl.mem subscribers id then begin
                 Hashtbl.remove subscribers id;
                 decr sub_count
               end;
               Hashtbl.length subscribers = 0)
        |> Option.get_or ~default:false
      in
      if empty then H.remove subscriptions key

    let post key v =
      log.debug (fun l -> l "New message posted. Beginning dispatch.");
      H.find_opt subscriptions key
      |> Option.iter (fun subscribers ->
             log.debug (fun l ->
                 l "Pushing new message to %i subscribers"
                   (Hashtbl.length subscribers));
             Hashtbl.iter
               (fun i f ->
                 log.debug (fun l ->
                     l "Pushing new message to subscriber #%i" i);
                 f v)
               subscribers)
  end

  let () =
    assert (not (Hashtbl.mem publications Desc.name));
    assert (Hashtbl.is_randomized ());
    Hashtbl.add publications Desc.name (module Pub)

  include Pub
end
