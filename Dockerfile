# syntax=docker/dockerfile:1.4

# Stage 1
# Node deps
###########
FROM node:lts-alpine3.17 as node
COPY package.json yarn.lock ./
RUN yarn

# Stage 2
# Photocaml build
#################
FROM ocaml/opam:alpine-3.17-ocaml-4.14 as build
WORKDIR /tmp/build
COPY --link --from=node node_modules/ ./node_modules
RUN sudo apk update && \
    sudo apk add libev-dev openssl-dev sqlite-dev
RUN sudo ln -f /usr/bin/opam-2.1 /usr/bin/opam
RUN opam init --reinit -ni
COPY photocaml.opam ./
RUN sudo chown -R opam:opam /tmp
RUN opam install . --deps-only --yes
COPY src/ ./src
COPY www/ ./www
COPY dune-project ./
RUN opam exec -- dune build @photocaml --profile=release

# Stage 3
# Custom vips build
###################
FROM alpine:3.17 as vips
RUN apk add xz gcc g++ cmake pkgconfig meson ninja \
            expat-dev gobject-introspection-dev libgsf-dev libexif-dev\
            libjpeg-turbo-dev tiff-dev libspng-dev openjpeg-dev
WORKDIR /vips
RUN wget https://github.com/libvips/libvips/releases/download/v8.14.1/vips-8.14.1.tar.xz
COPY conf/vips-8.14.1.tar.xz.sha256sum ./
RUN sha256sum -c vips-8.14.1.tar.xz.sha256sum
RUN tar xf vips-8.14.1.tar.xz
WORKDIR /vips/vips-8.14.1
RUN meson setup build --buildtype release --prefix /vips-dist
WORKDIR /vips/vips-8.14.1/build
RUN meson compile
RUN meson install
RUN rm -rf /vips-dist/include /vips-dist/share

# Stage 4
# Final image
#############
FROM alpine:3.17

# Install vips
COPY --link --from=vips /vips-dist /vips-dist
WORKDIR /vips-dist
RUN mv bin/* /usr/bin
#RUN mv include/* /usr/include
RUN mv lib/* /usr/lib

# Install photocaml
WORKDIR /photocaml
COPY --link --from=build /tmp/build/photocaml.exe ./
COPY --link --from=build /tmp/build/www/ ./www/

# Entry-point
COPY conf/entry-point.sh ./
ARG LOG_LEVEL=error
RUN chmod a+x entry-point.sh
ENTRYPOINT ["./entry-point.sh"]
