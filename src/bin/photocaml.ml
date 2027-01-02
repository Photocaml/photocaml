open Cmdliner

let fpath_dir =
  Arg.conv
    Fpath.
      ( (fun p ->
          let open Result in
          of_string p >|= to_dir_path),
        pp )

let fpath_dir_opt =
  Arg.conv
    Fpath.
      ( (fun p ->
          let open Result in
          if String.is_empty p then Ok None
          else of_string p >|= to_dir_path >|= Option.some),
        Format.pp_print_option pp )

module Common = struct
  let log_level =
    let doc =
      "Select logging verbosity. Possible values are 'debug', 'info', \
       'warning', 'error'. Defaults to 'warning'."
    in
    let level_conv =
      Arg.enum
        [
          ("debug", Logs.Debug);
          ("warn", Warning);
          ("error", Error);
          ("info", Info);
        ]
    in
    let env = Cmd.Env.info "LOG_LEVEL" in
    Arg.(value & opt level_conv Warning & info ~env [ "log-level" ] ~doc)

  let seed =
    let doc =
      "Fix the seed for random processes such as uuid generation. This is \
       useful for testing purposes but should NEVER be used in production."
    in
    Arg.(value & opt (some string) None & info [ "seed" ] ~doc)

  let library_dir =
    let doc = "Path to the root of the photo library." in
    Arg.(
      value
      & opt fpath_dir (Fpath.v "./library/")
      & info [ "library-root" ] ~doc)
end

let config =
  Term.(
    const Config.Cli_options.make
    $ Common.log_level $ Common.seed $ Common.library_dir)

module Serve = struct
  let _single =
    (* TODO can we restore that functionnality with vif ? *)
    let doc =
      "Tells the server to exit after the first request for debugging purposes."
    in
    Arg.(value & flag & info [ "single" ] ~doc)

  let interface =
    let doc =
      "Set the listening network interface. Defaults to \"localhost\". Use \
       \"0.0.0.0\" to listen on all interfaces."
    in
    Arg.(value & opt (some string) None & info [ "interface" ] ~doc)

  let port =
    let doc = "Set the listening port. Defaults to 8080" in
    Arg.(value & opt int 8080 & info [ "port" ] ~doc)

  let no_tls =
    let doc = "Run in plain http mode" in
    Arg.(value & flag & info [ "no-tls" ] ~doc)

  let base_url =
    let doc =
      "Indicates the based url used to access the server. This url should not \
       end with a trailing slash. For example \"https://photos.example.org\""
    in
    let env = Cmd.Env.info "BASE_URL" in
    Arg.(value & opt (some string) None & info [ "base-url" ] ~env ~doc)

  let term =
    Term.(
      const Server.main $ config $ interface $ port $ no_tls $ base_url
      $ const ())

  let cmd =
    let info =
      let doc = "start a photocaml server" in
      Cmd.info "serve" ~doc
    in
    Cmd.v info term
end

module Scan = struct
  let folder =
    let env =
      let doc = "a precise folder to scan" in
      Cmd.Env.info "DIR" ~doc
    in
    let doc = "The folder to scan. It must be a subfoldder of the library" in
    Arg.(value & pos 0 fpath_dir_opt None & info [] ~env ~docv:"DIR" ~doc)

  let warmup =
    let doc =
      "Fully warmup the cache by generating full size images and tiles"
    in
    let env = Cmd.Env.info "WARMUP" in
    Arg.(value & flag & info ~env [ "warmup" ] ~doc)

  let term = Term.(const Files.Scanner.offline_scan $ config $ warmup $ folder)

  let cmd =
    let info =
      let doc =
        "perform a full scan of the data directory and rebuild the cache"
      in
      Cmd.info "scan" ~doc
    in
    Cmd.v info term
end

module Db = struct
  module List_shares = struct
    let term = Term.(const Cli_db.list_shares $ config)

    let cmd =
      let info =
        let doc = "list all the shares and their keys" in
        Cmd.info "list-shares" ~doc
      in
      Cmd.v info term
  end

  module Create_account = struct
    let local =
      let doc =
        "Creates a new local user, whose files are kept organized in a \
         human-friendly way."
      in
      Arg.(value & flag & info [ "local" ] ~doc)

    let admin =
      let doc = "Gives (super)admin rights to the newly created user." in
      Arg.(value & flag & info [ "admin" ] ~doc)

    let term = Term.(const Cli_db.create_account $ config $ local $ admin)

    let cmd =
      let info =
        let doc = "create a new user account" in
        Cmd.info "create-account" ~doc
      in
      Cmd.v info term
  end

  let subcommands =
    let info =
      let doc = "db management utilities" in
      Cmd.info "db" ~doc
    in
    Cmd.group info [ List_shares.cmd; Create_account.cmd ]
end

let subcommands =
  let info =
    let doc = "a tile-enabled photo sharing server" in
    Cmd.info "photocaml" ~doc
  in
  Cmd.group ~default:Serve.term info [ Serve.cmd; Scan.cmd; Db.subcommands ]

let main () = exit (Cmd.eval subcommands)
let () = main ()
