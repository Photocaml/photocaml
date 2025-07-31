let card ~name ~url =
  let open Tyxml.Html in
  a
    ~a:[ a_class [ "button"; "is-larged"; "is-outlined" ]; a_href url ]
    [ txt name ]

let share_card { Model.Share.album; key; _ } =
  let url = Format.sprintf "/share/%a" Utils.Uuid.pp key in
  card ~name:album.name ~url

let album_card { Model.Album.name; uuid; _ } =
  let url = Format.sprintf "/album/%a" Utils.Uuid.pp uuid in
  card ~name ~url

let albums_section albums =
  let open Tyxml.Html in
  let list = List.map albums ~f:album_card in
  section
    ~a:[ a_class [ "section"; "content" ] ]
    [ h1 [ txt "Mes albums:" ]; div ~a:[ a_class [ "buttons" ] ] list ]

let shares_section shares =
  let open Tyxml.Html in
  let list = List.map shares ~f:share_card in
  section
    ~a:[ a_class [ "section"; "content" ] ]
    [
      h1 [ txt "Albums partagés avec moi:" ];
      div ~a:[ a_class [ "buttons" ] ] list;
    ]

let html request =
  let open Lwt.Syntax in
  Session.handle_with_user_or_unauthorized request @@ fun user ->
  let* can_create_albums = Model.Rights.can_create_albums request user in
  let* shares = Api.Share.list request in
  let* albums = Dream.sql request (Model.User.albums user) in
  let albums = Result.get_or ~default:[] albums in
  let html =
    Layouts.Main.make user ~can_create_albums ~css:"_home.css" ~title:"Accueil"
      [ albums_section albums; shares_section shares ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html
