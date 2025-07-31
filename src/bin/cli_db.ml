let log = Config.sub_log "photocaml.cli"

let list_shares (config : Config.t) =
  Lwt_main.run
  @@
  let%lwt db = Db.connect_single config in
  match%lwt Model.Share.list db () with
  | Ok l ->
      let fmt = Format.std_formatter in
      Format.fprintf fmt "Share key:\tAlbum name:@;";
      Format.pp_print_list Model.Share.print fmt l;
      Format.pp_print_newline fmt ();
      flush stdout;
      Lwt.return ()
  | Error _ -> failwith "todo: error handling"

let create_account (config : Config.t) =
  let open Lwt.Syntax in
  Lwt_main.run
  @@
  let* db = Db.connect_single config in
  let* () = Lwt_io.print "Enter username (min 3 characters)\n" in
  let* username = Lwt_io.(read_line stdin) in
  let* () = Lwt_io.print "Enter password (min 16 characters)\n" in
  let* password = Lwt_io.(read_line stdin) in
  let* result =
    Model.Account.create ~config db ~username ~local:false
      ~password:(Some password) ~email:None ()
  in
  match result with
  | Error (`Existing_user user) ->
      let* () =
        Lwt_io.print
          "Error: User already exists. Do you want to change her password ? \
           [y/N]\n"
      in
      let* yn = Lwt_io.(read_line stdin) in
      Printf.eprintf "\n%s %b\n" yn (String.equal yn "y");
      if not (String.equal yn "y") then Lwt.return_unit
      else begin
        match%lwt Model.Account.change_password ~password user db with
        | Ok () ->
            Lwt_io.print
            @@ Printf.sprintf "User %S password changed." user.username
        | Error `Invalid_password -> Lwt_io.print "Error: Invalid password."
        | _ -> Lwt.return_unit
      end
  | Error `Existing_email -> Lwt_io.print "Error: Already existing email."
  | Error `Invalid_username -> Lwt_io.print "Error: Invalid username."
  | Error `Invalid_email -> Lwt_io.print "Error: Invalid email."
  | Error `Invalid_password -> Lwt_io.print "Error: Invalid password."
  | Ok t ->
      Lwt_io.print @@ Printf.sprintf "User %S succesfully created" t.username
  | _ -> Lwt.return_unit
(* azertyuiopqsdfghjklm *)
