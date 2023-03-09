# syntax=docker/dockerfile:1.4

# Node deps
FROM node:lts-alpine3.17 as node
COPY package.json yarn.lock ./
RUN yarn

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
RUN opam exec -- dune build -p photocaml

FROM alpine:3.17
WORKDIR /photocaml
COPY --link --from=build /tmp/build/photocaml.exe ./
COPY --link --from=build /tmp/build/www/ ./www/
RUN apk update && \
    apk add libev-dev openssl-dev sqlite-dev \
            exiftool imagemagick vips-tools
COPY conf/entry-point.sh ./
RUN chmod a+x entry-point.sh
ENTRYPOINT ["./entry-point.sh"]
