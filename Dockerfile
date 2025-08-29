# syntax=docker/dockerfile:1.4

# Stage 1
# Photocaml build
#################
FROM ocaml/opam:alpine-ocaml-5.3 as build
WORKDIR /tmp/build
RUN sudo apk update && \
    sudo apk add libev-dev openssl-dev sqlite-dev argon2-dev
RUN sudo ln -f /usr/bin/opam-2.1 /usr/bin/opam
RUN opam init --reinit -ni
COPY photocaml.opam ./
RUN sudo chown -R opam:opam /tmp
# Install direct dependencies and dependencies of vendored libs
RUN opam install . --deps-only --yes
RUN opam install tyxml argon2 --deps-only --yes
# Node dependencies:
COPY package.json yarn.lock ./
RUN sudo apk add yarn
RUN yarn
# Project build:
COPY dune-project ./
COPY --chown=opam:opam src/ ./src
COPY --chown=opam:opam vendor/ ./vendor
COPY --chown=opam:opam www/ ./www
COPY --chown=opam:opam tools/ ./tools
RUN opam exec -- dune build @photocaml --profile=release

# Stage 2
# Custom vips build
###################
FROM alpine:3.22 as vips
RUN apk add xz gcc g++ cmake pkgconfig meson ninja\
    expat-dev gobject-introspection-dev libgsf-dev libexif-dev libarchive-dev\
    libjpeg-turbo-dev tiff-dev libspng-dev openjpeg-dev lcms2-dev
WORKDIR /vips
RUN wget https://github.com/libvips/libvips/releases/download/v8.17.1/vips-8.17.1.tar.xz
COPY conf/vips-8.17.1.tar.xz.sha256sum ./
RUN sha256sum -c vips-8.17.1.tar.xz.sha256sum
RUN tar xf vips-8.17.1.tar.xz
WORKDIR /vips/vips-8.17.1
RUN meson setup build --buildtype release --prefix /vips-dist
WORKDIR /vips/vips-8.17.1/build
RUN meson compile
RUN meson install
RUN rm -rf /vips-dist/include /vips-dist/share

# Stage 3'
# Photocaml tests
#################
FROM build as tests
RUN sudo apk add libev-dev openssl-dev sqlite-dev exiftool libgsf-dev xxhash\
            libspng-dev openjpeg-dev libexif-dev lcms2-dev argon2-dev

# Install vips
COPY --link --from=vips /vips-dist /vips-dist
WORKDIR /vips-dist
RUN sudo mv bin/* /usr/bin
RUN sudo cp -r lib/* /usr/lib

WORKDIR /tmp/build
COPY --chown=opam:opam tests/ ./tests
RUN opam exec -- dune runtest

# Stage 3
# Final image
#############
FROM alpine:3.22 as dist

# Install deps
RUN apk add libev-dev openssl-dev sqlite-dev exiftool libgsf-dev xxhash\
        libspng-dev openjpeg-dev libexif-dev lcms2-dev argon2-dev\
        libarchive-dev

# Install vips
COPY --link --from=vips /vips-dist /vips-dist
WORKDIR /vips-dist
RUN cp -rf bin/* /usr/bin
RUN cp -rf lib/* /usr/lib

# Install photocaml
WORKDIR /photocaml
COPY --link --from=build /tmp/build/photocaml.exe ./
COPY --link --from=build /tmp/build/www/ ./www/

# Entry-point
COPY conf/entry-point.sh ./
COPY conf/photocaml.toml ./
RUN chmod a+x entry-point.sh
ENTRYPOINT ["./entry-point.sh"]
