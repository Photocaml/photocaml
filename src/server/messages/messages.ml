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

module Marshal (T : sig
  type t
end) =
struct
  let encode (t : T.t) = Marshal.to_string t [] |> Base64.encode_string

  let decode_exn s : T.t =
    Base64.decode_exn s |> fun s -> Marshal.from_string s 0

  let encode_multiple (t : T.t list) =
    Marshal.to_string t [] |> Base64.encode_string

  let decode_multiple_exn s : T.t list =
    Base64.decode_exn s |> fun s -> Marshal.from_string s 0
end

module Update = struct
  type action = New | Deleted [@@deriving jsont]
  type 'a t = { action : action; values : 'a list }
end

module Comment = struct
  include Comment

  type update = { action : Update.action; values : t list } [@@deriving jsont]

  include Make_json_conv (Comment)
  module Marshal = Marshal (Comment)
end

module Image = struct
  module T = struct
    type t = {
      key : string;
      src : string;
      original_src : string;
      filename : string;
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
    [@@deriving yojson, jsont]
  end

  include T
  include Make_json_conv (T)
  module Marshal = Marshal (T)
end
