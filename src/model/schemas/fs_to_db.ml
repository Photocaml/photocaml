let log = Config.sub_log "photocaml.model.account"

type with_password = { account : t; password : Argon2.ID.encoded }

module Schema = struct
  let table =
    {| CREATE TABLE fsdb (
      id INTEGER PRIMARY KEY,
      basename VARCHAR(255) NOT NULL,
      parent BLOB,
      email VARCHAR(255) DEFAULT NULL UNIQUE,
      email_verified FLOAT DEFAULT NULL,
      date_created FLOAT,
      quota_mb INTEGER DEFAULT 4096 ) |}

  let migrations = Int_map.(empty |> add 2 Migration.Builder.(empty >> table))
end
