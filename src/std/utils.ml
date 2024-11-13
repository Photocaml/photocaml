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
