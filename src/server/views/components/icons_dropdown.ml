type choice = { id : string; icon : string; alt : string }
type t = { name : string; default : choice; choices : choice list }

let icon choice =
  let src = Printf.sprintf "/static/icons/%s.svg" choice.icon in
  Tyxml.Html.(img ~src ~alt:choice.icon ())

let html ~id ~default ~dropdown_items =
  let open Tyxml.Html in
  div
    ~a:[ a_id id; a_class [ "dropdown"; "is-hoverable"; "icons-dropdown" ] ]
    [
      div
        ~a:[ a_class [ "field"; "has-addons"; "dropdown-trigger" ] ]
        [
          p
            ~a:[ a_class [ "control" ] ]
            [
              button
                ~a:[ a_class [ "button"; "is-static" ] ]
                [ span ~a:[ a_class [ "icon"; "is-small" ] ] [ icon default ] ];
            ];
          p
            ~a:[ a_class [ "control" ] ]
            [
              button
                ~a:[ a_class [ "button"; "static" ] ]
                [
                  span
                    ~a:[ a_class [ "icon"; "is-small" ] ]
                    [
                      img ~src:"/static/icons/chevron-down.svg"
                        ~alt:"Select sort" ();
                    ];
                ];
            ];
        ];
      div
        ~a:[ a_class [ "dropdown-menu" ]; a_role [ "menu" ] ]
        [ div ~a:[ a_class [ "dropdown-content" ] ] dropdown_items ];
    ]

let dropdown_item ~id:_ ~default:_ (choice : choice) =
  let classes =
    (* if String.equal default.id choice.id then [ "is-active" ] else [] *)
    []
  in
  let open Tyxml.Html in
  a
    ~a:[ a_class ("dropdown-item" :: classes); a_user_data "id" choice.id ]
    [ icon choice ]

let id_of_name = Printf.sprintf "drop-%s"

let view { name; default; choices } =
  let id = id_of_name name in
  let dropdown_items = List.map ~f:(dropdown_item ~id ~default) choices in
  html ~id ~default ~dropdown_items
