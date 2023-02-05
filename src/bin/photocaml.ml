open Cmdliner

let serve_t = Term.(const Server.Main.main $ const ())

let cmd_serve =
  let info =
    let doc = "start a photocaml server" in
    Cmd.info "serve" ~doc
  in
  Cmd.v info serve_t

let warmup =
  let doc = "Fully warmup the cache by generating full size images and tiles" in
  Arg.(value & flag & info [ "warmup" ] ~doc)

let folder =
  let env =
    let doc = "a precise folder to scan" in
    Cmd.Env.info "DIR" ~doc
  in
  let doc = "The folder to scan." in
  Arg.(value & pos 0 string "" & info [] ~env ~docv:"DIR" ~doc)

let scan_t = Term.(const Data.Scanner.offline_scan $ warmup $ folder)

let cmd_scan =
  let info =
    let doc =
      "perform a full scan of the data directory and rebuild the cache"
    in
    Cmd.info "scan" ~doc
  in
  Cmd.v info scan_t

let subcommands =
  let info =
    let doc = "a tile-enabled photo sharing server" in
    Cmd.info "photocaml" ~doc
  in
  Cmd.group ~default:serve_t info [ cmd_serve; cmd_scan ]

let main () = exit (Cmd.eval subcommands)

let () =
  Memtrace.trace_if_requested ();
  main ()
