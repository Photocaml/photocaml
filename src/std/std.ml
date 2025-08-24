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
end

module Lwt_result = struct
  include Lwt_result

  let get_or_s ~default t =
    Lwt.bind t @@ function Ok v -> Lwt.return v | Error _ -> default

  let get_or ~default t =
    Lwt.bind t @@ function Ok v -> v | Error _ -> default

  let tee f t =
    Lwt_result.map
      (fun t ->
        f t;
        t)
      t

  module Syntax = struct
    include Syntax

    let ( let- ) t f = tee f t
  end
end

module Uuidm = struct
  include Uuidm
  include Uuid
end
