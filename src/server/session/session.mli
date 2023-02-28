type t

val of_request : Dream.request -> t
val update_share : t -> share_key:string -> unit Lwt.t
val get_share : t -> string option
val update_username : t -> username:string -> unit Lwt.t
val get_username : t -> string option
