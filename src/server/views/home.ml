let share_card { Model.Share.album; key; _ } =
  let uri = Format.sprintf "/share/%a" Utils.Uuid.pp key in
  let open Tyxml.Html in
  a
    ~a:[ a_class [ "button"; "is-larged"; "is-outlined" ]; a_href uri ]
    [ txt album.name ]

(* let albums_section user = *)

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
  let%lwt shares = Api.Share.list request in
  Session.handle_with_user_or_unauthorized request @@ fun user ->
  let%lwt can_create_albums = Model.Rights.can_create_albums request user in
  let html =
    Layouts.Main.make user ~can_create_albums ~css:"_home.css" ~title:"Accueil"
      [ shares_section shares ]
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) html |> Dream.html
