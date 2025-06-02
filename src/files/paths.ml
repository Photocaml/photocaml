(*

  Local photos:
  Root: <library>

  Managed photos:

  Root:   <data>
  Users:  <data>/users
  User:   <data>/users/FA/3C/<uuid>
  Item:  <data>/users/FA/3C/<uuid>/uploads/FA/3C/<uuid>

*)

module Managed = struct
  let root ~(config : Config.t) = config.data_folder
  let users ~config = Fpath.(root ~config / "users")

  let user ~config (user : Model.Account.t) =
    let uuid_path = Uuid_store.dir_of_uuid user.uuid in
    Fpath.(users ~config // uuid_path)

  let item ~config user' ~item_uuid =
    let uuid_path = Uuid_store.dir_of_uuid item_uuid in
    Fpath.(user ~config user' // uuid_path)
end
