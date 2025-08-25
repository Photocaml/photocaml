#!/bin/sh

# Installing dependencies on startup makes the image more lightweight
apk add libev-dev openssl-dev sqlite-dev exiftool libgsf-dev xxhash\
        libspng-dev openjpeg-dev libexif-dev lcms2-dev argon2-dev\
        libarchive-dev

./photocaml.exe scan

./photocaml.exe db create-account <<'EOF'
local_user
someniceandlongpassw0rd
y
EOF

./photocaml.exe --interface=photocaml --log-level=debug
