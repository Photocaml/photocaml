type container = Jpg

type source = {
  name : string;  (** name of the file without the extension *)
  path : string;
  path_in_data : string;
  container : container;
}

type t = { source : source; metadata : Metadata.t }
type images = t list

let size t =
  match t.metadata.angle with
  | D0 | D180 -> (t.metadata.width, t.metadata.height)
  | D90 | D270 -> (t.metadata.height, t.metadata.width)

let path_to_file ~(config : Config.t) t =
  Filename.concat config.data_folder t.path_in_data

let make_source ~(config : Config.t) ~path container =
  let name = Filename.basename path |> Filename.chop_extension in
  let path_in_data = String.(drop (length config.data_folder + 1) path) in
  { name; path; path_in_data; container }

let make ~make_meta source =
  let open Lwt.Syntax in
  let+ metadata = make_meta source in
  { source; metadata }
