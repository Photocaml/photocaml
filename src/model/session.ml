module Query = struct
  let table =
    {|
    CREATE TABLE dream_session (
      id TEXT PRIMARY KEY,
      label TEXT NOT NULL,
      expires_at REAL NOT NULL,
      payload TEXT NOT NULL) |}
end

type t = { user : User.t; share_key : string option; pseudonym : string option }
