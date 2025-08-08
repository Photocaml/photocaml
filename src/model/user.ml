include Types.User

let is_anonymous t = match t with Anonymous _ -> true | Registered _ -> false

let albums (owner : id) db =
  match owner with
  | Anonymous _ -> Lwt_result.return []
  | Registered { id; _ } -> Schemas.Album.of_user ~owner_id:id db

let owns_album (t : Account.t) (album : Types.Album.t) =
  Int.equal album.owner t.id
