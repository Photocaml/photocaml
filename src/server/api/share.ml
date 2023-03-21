let list request =
  Session.(get_shares (of_request request))
  |> String.Set.to_list
  |> Lwt_list.filter_map_p (fun share_key ->
         match%lwt Dream.sql request (Model.Share.of_key ~share_key) with
         | Ok opt -> Lwt.return opt
         | _ -> Lwt.return None)
