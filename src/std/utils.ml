open ContainersLabels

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
end

module Mime = struct
  type img = Jpeg

  let check_file_type filename =
    match
      Conan_unix.run_with_tree Conan_tree.tree filename
      |> Result.map Conan.Metadata.mime
    with
    | Ok (Some "image/jpeg") -> Ok Jpeg
    | Ok (Some _) | Ok None -> Error (`Msg "Unkexpected filetype")
    | Error err -> Error err

  let is_jpeg filename =
    match check_file_type filename with Ok Jpeg -> true | _ -> false
end
