open Brr

type route = string list

let of_uri uri =
  (* We should probably url decode componnents *)
  Uri.path uri |> Jstr.to_string |> String.split_on_char ~by:'/'

let rec get_item_key = function
  | [] -> None
  (* /share/:share_key/:item_key *)
  | "share" :: _share_key :: "" :: _ -> None
  | "share" :: _share_key :: item_key :: _ -> Some item_key
  | "album" :: _share_key :: "" :: _ -> None
  | "album" :: _share_key :: item_key :: _ -> Some item_key
  | _ :: tl -> get_item_key tl

let get_item_key uri = of_uri uri |> get_item_key

let rec replace_item_key ~new_key acc = function
  | [] -> acc
  | [ "share"; share_key ] | [ "share"; share_key; _ ] ->
      let tl = share_key :: "share" :: acc in
      if String.is_empty new_key then tl else new_key :: tl
  | [ "album"; album_key ] | [ "album"; album_key; _ ] ->
      let tl = album_key :: "album" :: acc in
      if String.is_empty new_key then tl else new_key :: tl
  | hd :: tl -> replace_item_key ~new_key (hd :: acc) tl

let replace_item_key ~new_key uri =
  let new_path = of_uri uri |> replace_item_key ~new_key [] |> List.rev in
  let path = String.concat ~sep:"/" new_path |> Jstr.of_string in
  Uri.with_uri ~path uri
