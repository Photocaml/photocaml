let list context =
  let session = Context.session context in
  Session.(get_shares session)
  |> String.Set.to_list
  |> List.filter_map ~f:(fun share_key ->
      (* todo: could be // ? *)
      let share_key =
        Uuidm.of_string share_key
        |> Option.get_exn_or
             "Session share keys should always be correct UUIDs."
      in
      match Context.sql context (Model.Share.of_key ~share_key) with
      | Ok opt -> opt
      | _ -> None)
