module Metadata = struct
  type orientation = D0 | D90 | D180 | D270

  type t = {
    width : int;
    height : int;
    angle : orientation;
    exif : string String.Map.t;
  }
end

module Account = struct
  type quota = Unlimited | Mb of int [@@deriving jsont]

  (* TODO Split id / infos ?*)
  type t = {
    id : int;
    uuid : Uuidm.t;
    active : bool;
    username : string;
    is_local : bool;
    is_admin : bool;
    email : string option;
    email_verified : float option;
    date_created : float;
    quota : quota;
  }
  [@@deriving jsont]
end

module Device = struct
  type device_info = { name : string; id : Uuidm.t }
end

module Album = struct
  (** Albums have various usages in photocaml:
      - [Primary] an album in the common sense
      - (TODO) [Group] to group similar images together
      - (TODO) [Quick_share] an album created to share quickly a specific set of
        photos *)
  type kind = Primary  (** an album in the "common" sense *)

  let kind_to_tag = function Primary -> "PRIM"
  let kind_of_tag = function "PRIM" | _ -> Primary

  type t = {
    id : int;
    uuid : Uuidm.t;
    owner : int;
    created_on : float;
    is_local : bool;
        (** Local albums are synchronized with the server filesystem. They must
            have a unique name *)
    kind : kind;
    parent_id : int option; (* TODO: nested albums support *)
    device_id : Uuidm.t option;
        (** Device albums are synchronized from a device such as a smartphone.
            They must have a unique name *)
    name : string;
    description : string option;
    featured_item_id : int option;
    path_in_library : Fpath.t option;
  }
end

module Item = struct
  type kind = Image

  let kind_to_tag = function Image -> "IMG"
  let kind_of_tag = function "IMG" | _ -> Image

  type source = {
    filename : string;  (** name of the file with its extension *)
    path_in_library : Fpath.t option;
    st_size : int;
    st_mtime : float;
    st_ctime : float;
    initial_file_hash : string;
    initial_file_size : int;
    deleted_on : float option;  (** deletion date of the file *)
    marked_for_device_deletion_on : float option;
        (** indicates if the item should be deleted from synchronized devices on
            the next synchronisation. *)
  }

  type t = {
    id : int; (* TODO: move to int *)
    uuid : Uuidm.t;  (** Warning: these should not be used for authorization. *)
    owner : Account.t;
    primary_album : Album.t option;
    kind : kind;
    date_taken : float;
    date_taken_offset : int;  (** Offset from UTC in minutes *)
    title : string;
    description : string option;
    source : source;
        (** TODO files handled by the user should be handled separately *)
    metadata : Metadata.t;
  }

  type items = t list
end

module User = struct
  type anon = { id : string; username : string; shares : String.Set.t }
  [@@deriving jsont]

  type id = Anonymous of anon | Registered of Account.t [@@deriving jsont]
  type t = { id : id }

  let username = function
    | Anonymous { username; _ } | Registered { username; _ } -> username

  let encode t = Marshal.to_string t []
  let decode s : t = Marshal.from_string s 0
end

module Session = struct
  type payload = A of User.anon | R of int [@@deriving jsont]

  type t = {
    id : string;
    label : string;
    expires_at : float;
    payload : payload;
  }
end

module Comment = struct
  (** Comments are attached to an album or a share:
      - Comments attached to a link-share are the only ones visible to users
        visiting this share. Different shares of the same album are sandboxed.
        Additionnaly, album owners might be able to see agreggated comments from
        the album view at some point, and maybe broadcast comments to all
        shares.
      - Comments attached to an album are only visible to the album owner. We
        might introduce a more private sharing feature based on user accounts
        that would make these comments useful.
      - Reactions are anonymous and counted accross all shares ? Maybe only
        red_heart ? Maybe make an option of each share or album ?

      - Rules for sub-albums remain to be established. *)

  type content =
    | Reaction of string
    | Text of { reaction : string option; text : string }

  type t = {
    id : int;
    parent_id : int option;
    uuid : Uuidm.t;
    item : Item.t option;
    album_id : int;
    share_id : int option;
    deleted : bool;
    post_time : float;
    author : User.id;
    content : content;
  }
end

module Tag = struct
  open Ppx_yojson_conv_lib.Yojson_conv.Primitives

  type script_result = { name : string; score : float; box : float list }
  [@@deriving yojson]

  type script_output = { results : script_result list } [@@deriving yojson]

  type position =
    | None
    | Box of { x_min : float; y_min : float; x_max : float; y_max : float }

  type t = { id : int option; name : string }
  type for_item = { tag : t; score : float option; position : position }
end
