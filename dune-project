(lang dune 3.0)

(source (github voodoos/photocaml))
(license MIT)
(authors "Ulysse Gérard")
(maintainers "ulysse@u31.fr")

(cram enable)
(generate_opam_files true)

(package
 (name photocaml)
 (synopsis "An OCaml photo gallery server")
 (description "Wuilt with the Dream framework and the Photoswipe lightbox")
 (depends
  brr
  cmdliner
  containers
  dream
  memtrace))
