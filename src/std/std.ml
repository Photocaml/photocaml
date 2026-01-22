include Std_js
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
module Vivif = struct
  open Vif

  let empty_response error =
    let open Response.Syntax in
    let* () = Response.empty in
    Response.respond error
end
