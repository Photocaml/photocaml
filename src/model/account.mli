val log : Dream.sub_log

type quota = Unlimited | Mb of int  (** Quota in megabytes. *)

type t = {
  id : int;
  active : bool;  (** Whether this account is active or not *)
  username : string;
  email : string option;
  email_verified : float option;
  date_created : float; (* Unix timestamp dating the account's creation. *)
  quota : quota;  (** The User's [quota]. *)
}

module Schema : sig
  val table : string
  val migrations : string Migration.Staged.t Int_map.t
end

module Query : sig
  val without_password : t Caqti_type.t
end

val validate_username : string -> (string, [> `Invalid_username ]) result
val validate_password : string -> (string, [> `Invalid_password ]) result
val validate_email : string -> (string, [> `Invalid_email ]) result

val create :
  (module Caqti_lwt.CONNECTION) ->
  ?active:bool ->
  username:string ->
  email:string option ->
  ?email_verified:float ->
  password:string ->
  unit ->
  ( t,
    [> `Existing_email
    | `Existing_username
    | `Invalid_email
    | `Invalid_password
    | `Invalid_username
    | `Argon2_error of Argon2.ErrorCodes.t
    | Caqti_error.t ] )
  Lwt_result.t

val check_auth :
  (module Caqti_lwt.CONNECTION) ->
  username:string ->
  pwd:string ->
  ( t,
    [> `Unknown_user
    | `Incorrect_password
    | Caqti_error.call_or_retrieve
    | `Argon2_error of Argon2.ErrorCodes.t ] )
  Lwt_result.t

val get_by_id :
  (module Caqti_lwt.CONNECTION) ->
  id:int ->
  (t, [> Caqti_error.call_or_retrieve ]) result Lwt.t
