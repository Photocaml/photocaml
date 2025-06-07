module Image = Model.Image

let log = Config.sub_log "photocaml.files.store"
let can_read (img : Image.t) = Model.Rights.Image (img, `Read)

let handle ~config:_ request =
  match Dream.param request "item_key" |> Uuidm.of_string with
  | None -> Dream.empty `Bad_Request
  | Some uuid -> (
      match Dream.param request "size" |> Cache.component_of_string with
      | None -> Dream.empty `Bad_Request
      | Some _size -> (
          log.debug (fun l -> l "Looking for %a" Uuidm.pp uuid);
          match%lwt Dream.sql request (Image.find_by_key ~uuid) with
          | Error _ -> Dream.empty `Bad_Request
          | Ok None -> Dream.empty `Not_Found
          | Ok (Some img) ->
              Session.handle_with_user_if_authorized request (can_read img)
                (fun _ -> Dream.empty `OK)))
