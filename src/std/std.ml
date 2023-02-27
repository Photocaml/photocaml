include Std_js
module Utils = Utils
module Fpath = Fpath

module Caqti_type = struct
  include Caqti_type

  module Std = struct
    include Std

    let fpath =
      let encode path = Result.return @@ Fpath.to_string path in
      let decode path = Result.return @@ Fpath.v path in
      custom ~encode ~decode string
  end
end
