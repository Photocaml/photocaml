open Brr

type route = string list

let of_uri uri =
  (* We should probably url decode componnents *)
  Uri.path uri |> Jstr.to_string |> String.split_on_char ~sep:'/'

let rec get_item_uuid = function
  | [] -> None
  (* /share/:share_key/:item_key *)
  | "share" :: _share_key :: "" :: _ -> None
  | "share" :: _share_key :: item_uuid :: _ -> Some item_uuid
  | "album" :: _share_key :: "" :: _ -> None
  | "album" :: _share_key :: item_uuid :: _ -> Some item_uuid
  | _ :: tl -> get_item_uuid tl

let get_item_key uri = of_uri uri |> get_item_uuid

let rec replace_item_key ~uuid acc = function
  | [] -> acc
  | [ "share"; share_key ] | [ "share"; share_key; _ ] ->
      let tl = share_key :: "share" :: acc in
      if String.is_empty uuid then tl else uuid :: tl
  | [ "album"; album_key ] | [ "album"; album_key; _ ] ->
      let tl = album_key :: "album" :: acc in
      if String.is_empty uuid then tl else uuid :: tl
  | hd :: tl -> replace_item_key ~uuid (hd :: acc) tl

let replace_item_uuid ~uuid uri =
  let new_path = of_uri uri |> replace_item_key ~uuid [] |> List.rev in
  let path = String.concat ~sep:"/" new_path |> Jstr.of_string in
  Uri.with_uri ~path uri
