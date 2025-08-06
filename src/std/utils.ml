open ContainersLabels

let try_libev (log : Dream.sub_log) () =
  try
    Lwt_engine.set
      (new Lwt_engine.libev ~backend:Lwt_engine.Ev_backend.kqueue ())
  with Lwt_sys.Not_available _ ->
    log.warning (fun log ->
        log
          "Current LWT version lacks support for the 'libev' backend. Running \
           this server with the 'select' backend is not recommended due to the \
           ge number of file descriptors used. You should check that lwt is \
           built with libev support. See \
           https://github.com/ocsigen/lwt/issues/740")

module Path = struct
  let dir_exist path = try Sys.is_directory path with Sys_error _ -> false

  let mkdir_multi ~path permissions =
    let dirs = String.split ~by:Filename.dir_sep path in
    ignore
    @@ List.fold_left dirs ~init:"" ~f:(fun acc dir ->
           let path = Filename.concat acc dir in
           if Sys.file_exists path && Sys.is_directory path then path
           else (
             Sys.mkdir path permissions;
             path))

  let mkdirs ~perm path =
    let acc, dirs =
      match Fpath.segs path with "" :: path -> ("/", path) | path -> ("", path)
    in
    Lwt_list.fold_left_s
      (fun acc dir ->
        let open Lwt.Syntax in
        let path = Filename.concat acc dir in
        let* exists = Lwt_unix.file_exists path in
        if exists then Lwt.return path
        else
          let+ () = Lwt_unix.mkdir path perm in
          path)
      acc dirs
    |> Lwt.map ignore
end

let time ~name ~log ~f =
  let before = Sys.time () in
  let return = f () in
  log (Format.sprintf "%s took %fs" name (Sys.time () -. before));
  return

module Uuid = Uuid

module Argon2 : sig
  include module type of Argon2

  type encoded
end = struct
  include Argon2
end

module Error_handling = struct
  let log_caqti_error (log : Dream.sub_log) err =
    log.error (fun log ->
        match err with
        | #Caqti_error.t as err -> log "%a" Caqti_error.pp err
        | _ -> ());
    err

  let lwt_log_caqti_error (log : Dream.sub_log) f =
    Lwt_result.map_error (log_caqti_error log) f

  let log_call_or_retrieve_error (log : Dream.sub_log) err =
    Lwt_result.map_error
      (fun err ->
        log.error (fun log ->
            match err with
            | #Caqti_error.call_or_retrieve as err ->
                log "%a" Caqti_error.pp err
            | _ -> ());
        err)
      err
end

module Mime = struct
  type img = Jpeg

  let check_file_type filename =
    match
      Conan_unix.run_with_tree Conan_tree.tree filename
      |> Result.map Conan.Metadata.mime
    with
    (* https://github.com/mirage/conan?tab=readme-ov-file#experimental
       conan is experimental and for the usage point of view, it can leak
       exceptions such as Unimplemented feature. *)
    | exception exn -> Error (`Msg (Printexc.to_string exn))
    | Ok (Some "image/jpeg") -> Ok Jpeg
    | Ok (Some _) | Ok None -> Error (`Msg "Unkexpected filetype")
    | Error err -> Error err

  let is_jpeg filename =
    match check_file_type filename with Ok Jpeg -> true | _ -> false
end

(* [sanitize_filename ?replacement filename] replaces all characters in
   [filename] by [replacement] (defaults to ['_']) except for letters, numbers,
   latin1 accents, dashes and spaces.

   TODO: this feels very hackish *)
let sanitize_filename ?(replacement = '_') filename =
  let replacement = Uchar.of_char replacement in
  let buf = Buffer.create (String.length filename) in
  let () =
    Uutf.String.fold_utf_8
      (fun () _ -> function
        | `Malformed _ -> ()
        | `Uchar uc -> (
            try
              let char = Uchar.to_char uc in
              let c = Char.to_int char in
              if
                not
                  (c = 32 || c = 45
                  || (c >= 65 && c <= 90)
                  || (c >= 97 && c <= 122)
                  || (c >= 48 && c <= 57)
                  || (c >= 192 && c <= 255))
              then Uutf.Buffer.add_utf_8 buf replacement
              else Uutf.Buffer.add_utf_8 buf uc
            with Invalid_argument _ -> Uutf.Buffer.add_utf_8 buf replacement))
      () filename
  in
  Buffer.contents buf
