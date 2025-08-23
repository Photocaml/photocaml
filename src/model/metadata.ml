include Types.Metadata

let log = Config.sub_log "photocaml.metadata"

let orientation_to_string = function
  | D0 -> "d0"
  | D90 -> "d90"
  | D180 -> "d180"
  | D270 -> "d270"

let find field t = String.Map.find_opt field t.exif
let iso = find "ISO"
let width t = find "width" t |> Option.get_exn_or "no width" |> int_of_string
let height t = find "height" t |> Option.get_exn_or "no height" |> int_of_string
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
let parse s =
  (* exiftool -csv should output two line, the first one with the column names
     and the second one with the values. *)
  (* todo handle errors *)
  let lines = String.lines s in
  let exif =
    match lines with
    | [ headers; raw_values ] -> (
        let by = "," in
        let headers = String.split ~by headers in
        let values = split_values raw_values in
        let init = String.Map.empty in
        try
          List.fold_left2 ~init headers values ~f:(fun acc h v ->
              let h = String.trim h in
              let v = String.trim v in
              String.Map.add h v acc)
        with Invalid_argument s ->
          log.error (fun log ->
              log
                "Failed to parse metadata.\n\
                 Headers (%i): %s\n\
                 Input: %s\n\
                 Parsed (%i): %s"
                (List.length headers)
                (String.concat ~sep:"++" headers)
                raw_values (List.length values)
              @@ String.concat ~sep:"++" values);
          raise (Invalid_argument s))
    | _ -> assert false
  in
  let width = String.Map.find "ImageWidth" exif |> int_of_string in
  let height = String.Map.find "ImageHeight" exif |> int_of_string in
  { width; height; angle = orientation_ exif; exif }

let write (t : t) path =
  let open Lwt.Syntax in
  let* file = Lwt_io.open_file ~mode:Output path in
  Lwt_io.write_value file t

let read path : t Lwt.t =
  let open Lwt.Syntax in
  let* file = Lwt_io.open_file ~mode:Input path in
  Lwt_io.read_value file
