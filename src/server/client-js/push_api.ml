open Brr
open Brr_webworkers.Service_worker

let to_base_64 (t : Tarray.uint8) =
  Jv.call (Tarray.to_jv t) "toBase64" [||] |> Jv.to_jstr

module Push_subscription = struct
  type t = Jv.t

  include (Jv.Id : Jv.CONV with type t := t)

  let endpoint t = Jv.get t "endpoint" |> Jv.to_jstr
  let expiration_time t = Jv.get t "expirationTime"

  type options =
    { user_visible_only : bool; application_server_key : Tarray.Buffer.t }

  let options t =
    let obj = Jv.get t "options" in
    let user_visible_only = Jv.get obj "userVisibleOnly" |> Jv.to_bool in
    let application_server_key =
      Jv.get obj "applicationServerKey" |> Tarray.Buffer.of_jv
    in
    { user_visible_only; application_server_key }

  (** Resolves to a boolean value when the current subscription is successfully
      unsubscribed. *)
  let unsubscribe t =
    Jv.call t "unsubscribe" [||] |> Fut.of_promise ~ok:Jv.to_bool
end

module Push_manager = struct
  type t = Jv.t

  include (Jv.Id : Jv.CONV with type t := t)

  type subscribe_opts = Jv.t

  let subscribe_opts ?application_server_key ?user_visible_only () =
    let o = Jv.obj [||] in
    Jv.set_if_some o "applicationServerKey" application_server_key;
    Jv.Bool.set_if_some o "userVisibleOnly" user_visible_only;
    o

  let subscribe ?subscribe_opts (t : t) : Push_subscription.t Fut.or_error =
    let options = Option.to_list subscribe_opts |> Array.of_list in
    Jv.call t "subscribe" options |> Fut.of_promise ~ok:Push_subscription.of_jv

  let get_subscription t : Push_subscription.t option Fut.or_error =
    Jv.call t "getSubscription" [||]
    |> Fut.of_promise ~ok:(Jv.to_option Push_subscription.of_jv)
end

let push_manager registration =
  Jv.get (Registration.to_jv registration) "pushManager"

module Push_message_data = struct
  type t = Jv.t
end

module Ev = struct
  let push : Push_message_data.t Ev.type' = Ev.Type.create (Jstr.v "push")

  let push_subscription_change : Ev.void =
    Ev.Type.void (Jstr.v "pushsubscriptionchange")
end
