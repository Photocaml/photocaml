let dir_of_uuid_v7 uuid =
  let ascii = Utils.Uuid.to_string uuid in
  (* 00000000-0001-7000-9D03-272EED924A12 *)
  (*                    ^^^^              *)
  let first = String.sub ascii ~pos:19 ~len:2 in
  let second = String.sub ascii ~pos:21 ~len:2 in
  Fpath.of_segs [ first; second; ascii ]

let dir_of_uuid uuid =
  match Uuidm.version uuid with
  | 7 -> dir_of_uuid_v7 uuid
  | _ -> failwith "not implemented"
