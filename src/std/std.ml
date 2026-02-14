include Std_js
module Log = (val Logs.Src.create "std" |> Logs.src_log)
module Utils = Utils

(* Re-exposed the modules shadowed in Std_js. *)
module Format = ContainersLabels.Format
module Printexc = Stdlib.Printexc

module Caqti_type = struct
  include Caqti_type

  module Std = struct
    include Std

    let fpath =
      let encode path = Result.return @@ Fpath.to_string path in
      let decode path = Result.return @@ Fpath.v path in
      custom ~encode ~decode string
  end
end

module Fpath = struct
  include Fpath

  (* If root in not specified a relative path is made *)
  (* todo it is wrong, root should be the first segment if not specified *)
  let of_segs ?(root = Fpath.v ".") segs =
    List.fold_left ~init:root ~f:Fpath.add_seg segs |> Fpath.normalize

  let cwd () = Sys.getcwd () |> Fpath.v
  let to_quoted_string t = Filename.quote (to_string t)
end

module Uuidm = struct
  include Uuidm
  include Uuid

  let jsont =
    Jsont.map ~dec:Uuidm.unsafe_of_binary_string ~enc:Uuidm.to_binary_string
      Jsont.string
end

let tee f v =
  f v;
  v

module Miounix = struct
  let file_exists name =
    let path = Fpath.to_string name in
    Miou.yield ();
    match Unix.access path [ Unix.F_OK ] with
    | exception Unix.Unix_error (Unix.ENOENT, _, _) -> false
    | () -> true

  let unlink path =
    Miou.yield ();
    Unix.unlink @@ Fpath.to_string path

  let stat path =
    Miou.yield ();
    Unix.stat @@ Fpath.to_string path

  let run' ?(stdout_w = Unix.stdout) (name, args) () =
    Log.debug (fun m ->
        m "Create process: %S %S" name
        @@ Array.fold_left ~f:(fun acc s -> acc ^ " " ^ s) ~init:"" args);
    let pid = Unix.create_process name args Unix.stdin stdout_w Unix.stderr in
    Log.debug (fun m -> m "Process created with PID %i" pid);
    let c = Miou.Computation.create () in
    let handler _sigchld =
      Log.debug (fun m -> m "Awaiting pid %i" pid);
      match Unix.waitpid [ WNOHANG ] pid with
      | 0, _ -> ()
      | pid', status ->
          assert (pid' = pid);
          Log.debug (fun m -> m "Got pid %i" pid);
          ignore (Miou.sys_signal Sys.sigchld Sys.Signal_default);
          assert (Miou.Computation.try_return c status)
    in
    ignore (Miou.sys_signal Sys.sigchld (Sys.Signal_handle handler));
    Log.debug (fun m -> m "Returning computation");
    c

  let pread cmd =
    let stdout_r, stdout_w = Unix.pipe ~cloexec:true () in
    let stdout_in = Unix.in_channel_of_descr stdout_r in
    let status = run' ~stdout_w cmd () in
    let status = Miou.Computation.await_exn status in
    let () = Unix.close stdout_w in
    let stdout = In_channel.input_all stdout_in in
    let () = Unix.close stdout_r in
    (status, stdout)

  let run ?stdout_w cmd = Miou.Computation.await_exn @@ run' ?stdout_w cmd ()

  let pread_line cmd =
    let stdout_r, stdout_w = Unix.pipe ~cloexec:true () in
    let stdout_in = Unix.in_channel_of_descr stdout_r in
    let status = run ~stdout_w cmd in
    let stdout = In_channel.input_line stdout_in |> Option.get_or ~default:"" in
    let () = Unix.close stdout_r in
    (status, stdout)
end

module Vivif = struct
  open Vif

  let empty_response error =
    let open Response.Syntax in
    let* () = Response.empty in
    Response.respond error
end
