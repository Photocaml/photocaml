include Types.Metadata
module Log = (val Config.sub_log "photocaml.metadata")

let orientation_to_string =
  (* https://stackoverflow.com/a/40055711 *)
  function
  | D0 -> "d0" (* TopLeft - 1*)
  | D90 -> "d90" (* RightTop - 6 *)
  | D180 -> "d180" (* BottomRight - 3 *)
  | D270 -> "d270" (* LeftBottom - 8 *)

let orientation_from_magick_string = function
  | "RightTop" -> D90
  | "BottomRight" -> D180
  | "LeftBottom" -> D270
  | "TopLeft" | _ -> D0

let find field t = String.Map.find_opt field t.exif
let iso = find "ISO"
let date_time_original t = find "DateTimeOriginal" t
let offset_time_original t = find "OffsetTimeOriginal" t

let sub s pos len =
  try Some (String.sub s ~pos ~len) with Invalid_argument _ -> None

let tz_offset t =
  let open Option in
  let* oto = offset_time_original t in
  (* "+01:00" *)
  let extract pos len =
    let* s = sub oto pos len in
    Int.of_string s
  in
  let* sign = sub oto 0 1 in
  let* hours = extract 1 2 in
  let+ minutes = extract 4 2 in
  let minutes = (hours * 60) + minutes in
  if String.equal "-" sign then -minutes else minutes

let date_time_original_f t =
  let open Option in
  let* dto = date_time_original t in
  (* "2023:01:05 17:36:58" *)
  let extract pos len =
    let* s = sub dto pos len in
    Int.of_string s
  in
  let* year = extract 0 4 in
  let* month = extract 5 2 in
  let* day = extract 8 2 in
  let* hours = extract 11 2 in
  let* minutes = extract 14 2 in
  let* seconds = extract 17 2 in
  let tz_offset = Option.get_or ~default:0 (tz_offset t) in
  Ptime.of_date_time ((year, month, day), ((hours, minutes, seconds), tz_offset))

let orientation_ exif =
  let raw =
    String.Map.find_opt "Orientation" exif |> Option.value ~default:""
  in
  if String.find ~sub:"270" raw >= 0 then D270
  else if String.find ~sub:"180" raw >= 0 then D180
  else if String.find ~sub:"90" raw >= 0 then D90
  else D0

let orientation t : orientation = orientation_ t.exif

let split_values values =
  let values = String.to_list values in
  let to_string acc = String.of_list @@ List.rev acc in
  let rec group acc = function
    | ',' :: tl -> to_string acc :: group [] tl
    | '"' :: tl -> begin
        match quoted [] tl with
        | v, [] -> [ to_string v ]
        | v, tl -> to_string v :: group [] tl
      end
    | c :: tl -> group (c :: acc) tl
    | [] -> [ to_string acc ]
  and quoted acc = function
    | '"' :: '"' :: tl -> quoted ('"' :: acc) tl
    | '"' :: ',' :: tl | '"' :: tl -> (acc, tl)
    | c :: tl -> quoted (c :: acc) tl
    | [] -> assert false
  in
  group [] values

(* FIXME parsing exiftool csv output is so wrong *)
let from_exiftool_csv s =
  (* exiftool -csv should output two line, the first one with the column names
     and the second one with the values. *)
  (* todo handle errors *)
  let lines = String.lines s in
  try
    let exif =
      match lines with
      | [ headers; raw_values ] ->
          let by = "," in
          let headers = String.split ~by headers in
          let values = split_values raw_values in
          let init = String.Map.empty in
          List.fold_left2 ~init headers values ~f:(fun acc h v ->
              let h = String.trim h in
              let v = String.trim v in
              String.Map.add h v acc)
      | _ -> raise (Invalid_argument "")
    in
    let width = String.Map.find "ImageWidth" exif |> int_of_string in
    let height = String.Map.find "ImageHeight" exif |> int_of_string in
    Ok { width; height; angle = orientation_ exif; exif }
  with Invalid_argument _ | Not_found ->
    Log.err (fun log -> log "Failed to parse metadata from exiftool.\n%s" s);
    Error s

let exiftool_command source =
  ("", [| "exiftool"; "-csv"; Fpath.to_string source |])

let magick_identify_command source =
  ( "",
    [|
      "magick";
      "identify";
      "-format";
      "'%%w:%%h:%%[orientation]:%%[EXIF:*]'";
      Fpath.to_string source;
    |] )

let from_magick ?(init = String.Map.empty) s =
  (*
6048$4024$TopLeft$exif:Artist=ULYSSE GERARD
exif:BodySerialNumber=6072994
exif:CFAPattern=.
exif:ColorSpace=1
exif:ComponentsConfiguration=...
*)
  match String.split_on_char ~by:'$' s with
  | width :: height :: orientation :: exif ->
      let open Option in
      let* width = int_of_string_opt width in
      let+ height = int_of_string_opt height in
      let angle = orientation_from_magick_string orientation in
      let exif =
        let pairs = String.concat ~sep:"$" exif |> String.split ~by:"exif:" in
        List.fold_left pairs ~init ~f:(fun map e ->
            match String.Split.left ~by:"=" e with
            | Some (key, value) -> String.Map.add key value map
            | None -> map)
      in
      { width; height; angle; exif }
  | _ ->
      Log.err (fun l -> l "Failed to parse magick output:\n%s" s);
      None

let read source =
  let open Lwt.Syntax in
  let* exif = Lwt_process.pread @@ exiftool_command source in
  match from_exiftool_csv exif with
  | Ok metadata -> Lwt_result.return metadata
  | Error exif_str -> (
      let init = String.Map.singleton "exiftool_csv" exif_str in
      let+ magick = Lwt_process.pread @@ magick_identify_command source in
      match from_magick ~init magick with
      | None -> Error (String.Map.add "magick_out" magick init)
      | Some metadata -> Ok metadata)
