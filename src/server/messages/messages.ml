open Ppx_yojson_conv_lib.Yojson_conv.Primitives

module type S = sig
  type t

  val encode : t -> string
  val decode_exn : string -> t
  val encode_multi : t list -> string
  val decode_multi_exn : string -> t list
end

module Make_json_conv (T : sig
  type t [@@deriving yojson]
end) =
struct
  open T

  type nonrec list = t list [@@deriving yojson]

  let encode t = t |> yojson_of_t |> Yojson.Safe.to_string
  let decode_exn s = s |> Yojson.Safe.from_string |> t_of_yojson
  let encode_multi t = t |> yojson_of_list |> Yojson.Safe.to_string
  let decode_multi_exn s = s |> Yojson.Safe.from_string |> list_of_yojson
end

module Comment = struct
  include Comment
  include Make_json_conv (Comment)
end

module Image = struct
  module T = struct
    type t = {
      key : string;
      src : string;
      width : int;
      height : int;
      msrc : string;
      tileType : string;
      tileUrl : string;
      tileSize : int;
      tileOverlap : int;
      maxWidth : int;
      maxHeight : int;
      maxZoomWidth : int;
      thumbCropped : string;
      comment_count : int;
    }
    [@@deriving yojson]
  end

  include T
  include Make_json_conv (T)
end
