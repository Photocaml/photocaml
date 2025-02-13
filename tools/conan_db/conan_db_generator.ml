let jpeg = Conan_magic_database.conan_jpeg
let tree = List.fold_left Conan.Tree.merge Conan.Tree.empty [ jpeg ]

let () =
  let out = open_out "conan_tree.ml" in
  Format.fprintf
    (Format.formatter_of_out_channel out)
    "let tree = %a" Conan.Tree.serialize tree;
  close_out out
