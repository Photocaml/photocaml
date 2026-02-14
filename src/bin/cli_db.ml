let log = Config.sub_log "photocaml.cli"

let list_shares (cli_options : Config.Cli_options.t) =
  Miou_unix.run @@ fun () ->
  Config.with_rng cli_options @@ fun config ->
  Caqti_miou.Switch.run @@ fun switch ->
  let db = Db.connect_single config switch in
  match Model.Share.list db () with
  | Ok l ->
      let fmt = Format.std_formatter in
      Format.fprintf fmt "Share key:\tAlbum name:@;";
      Format.pp_print_list Model.Share.print fmt l;
      Format.pp_print_newline fmt ();
      flush stdout;
      ()
  | Error _ -> failwith "todo: error handling"

let create_account (cli_options : Config.Cli_options.t) local is_admin =
  Miou_unix.run @@ fun () ->
  Config.with_rng cli_options @@ fun config ->
  Caqti_miou.Switch.run @@ fun switch ->
  let db = Db.connect_single config switch in
  let () = Format.printf "Enter username (min 3 characters)\n" in
  let username = read_line () in
  let () = Format.printf "Enter password (min 16 characters)\n" in
  let password = read_line () in
  let result =
    Model.Account.create ~config db ~username ~local ~is_admin
      ~password:(Some password) ~email:None ()
  in
  match result with
  | Error (`Existing_user user) ->
      let () =
        Format.printf
          "Error: User already exists. Do you want to change her password ? \
           [y/N]\n"
      in
      let yn = read_line () in
      if not (String.equal yn "y") then ()
      else begin
        match Model.Account.change_password ~password user db with
        | Ok () -> Format.printf "User %S password changed." user.username
        | Error `Invalid_password -> Format.printf "Error: Invalid password."
        | _ -> ()
      end
  | Error `Existing_email -> Format.printf "Error: Already existing email."
  | Error `Invalid_username -> Format.printf "Error: Invalid username."
  | Error `Invalid_email -> Format.printf "Error: Invalid email."
  | Error `Invalid_password -> Format.printf "Error: Invalid password."
  | Ok t -> Format.printf "User %S succesfully created" t.username
  | _ -> ()
(* azertyuiopqsdfghjklm *)
