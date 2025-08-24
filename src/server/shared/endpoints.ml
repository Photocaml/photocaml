(* type 'a updatable = Set of 'a | Do_nothing *)

module Album = struct
  module Update = struct
    let method_ = `PUT

    type params = {
      featured_item : string option option;
          (** TODO use a dedicated variant once jsont will support it *)
    }
    [@@deriving jsont]

    let route = Printf.sprintf "/api/album/%s/update"
  end
end
