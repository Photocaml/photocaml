module Schema = struct
  let table =
    {|
    CREATE TABLE dream_session (
      id TEXT PRIMARY KEY,
      label TEXT NOT NULL,
      expires_at REAL NOT NULL,
      payload TEXT NOT NULL) |}

  let migrations = [| [| [ table ] |]; [||] |]
end
