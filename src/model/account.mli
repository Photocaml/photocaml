val log : Dream.sub_log

type t = {
  id : int;
  active : bool;
  username : string;
  email : string option;
  email_verified : float option;
  date_created : float;
}

module Schema : sig
  val table : string
  val migrations : string Migration.Staged.t Int_map.t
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
