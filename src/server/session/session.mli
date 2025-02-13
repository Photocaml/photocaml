type t
type shares = String.Set.t

val of_request : Dream.request -> t
val add_share : t -> share_key:string -> unit Lwt.t
val get_shares : t -> shares
val update_username : t -> username:string -> unit Lwt.t
val get_username : t -> string option
val renew_session_after_login : Dream.request -> Model.Account.t -> unit Lwt.t
val user_is_signed_in : t -> bool
