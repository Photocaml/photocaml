(lang dune 3.0)

(source
 (github voodoos/photocaml))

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
  re
  brr
  lwd
  brr-lwd
  (caqti-driver-sqlite3
   (>= "2.1.1"))
  cmdliner
  containers
  containers-data
  conf-libev ; Required for Lwt
  (dream
   (>= "1.0.0~alpha8"))
  dream-encoding
  (emoji
   (>= "2.0.0"))
  fpath
  conan
  conan-database
  conan-unix
  emile
  (httpun-ws
   (>= "0.2.0")); see https://github.com/anmonteiro/httpun-ws/pull/73
  conf-libev
  lwt
  lwt_ppx
  (mirage-crypto-rng
   (>= "1.2.0"))
  (ppx_yojson_conv
   (>= "v0.16.0"))
  jsont
  bytesrw
  toml
  ; tyxml
  uuidm
  ; argon2
  ; vendored emoji deps
  cohttp-lwt-unix
  ))
