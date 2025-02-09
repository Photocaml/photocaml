let log = Config.sub_log "photocaml.model.account"

type t = {
  id : int;
  active : bool;
  username : string;
  email : string option;
  email_verified : bool;
  date_created : float;
}

type with_password = { account : t; password : Utils.Argon2.encoded }

module Schema = struct
  let table =
    {| CREATE TABLE accounts (
      id INTEGER PRIMARY KEY,
      active BOOLEAN DEFAULT true,
      username VARCHAR(255) UNIQUE,
      password VARCHAR(255),
      salt VARCHAR(255),
      email VARCHAR(255) DEFAULT NULL,
      email_verified BOOLEAN DEFAULT false,
      date_created FLOAT) |}

  let migrations = Int_map.(empty |> add 3 Migration.Builder.(empty >> table))
end
