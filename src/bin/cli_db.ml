let list_shares (config : Config.t) =
  Lwt_main.run
  @@ let%lwt db = Db.connect_single config in
     match%lwt Model.Share.list db () with
     | Ok l ->
         let fmt = Format.std_formatter in
         Format.fprintf fmt "Share key:\tAlbum name:@;";
         Format.pp_print_list Model.Share.print fmt l;
         Format.pp_print_newline fmt ();
         flush stdout;
         Lwt.return ()
     | Error _ -> failwith "todo: error handling"
