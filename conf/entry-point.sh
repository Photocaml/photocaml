#!/bin/sh

# Installing dependencies on startup makes the image more lightweight
apk add libev-dev openssl-dev sqlite-dev exiftool libgsf-dev xxhash\
        libspng-dev openjpeg-dev libexif-dev lcms2-dev argon2-dev\
        libarchive-dev


./photocaml.exe db create-account --local --admin <<'EOF'
local-user
someamazingpasswordthatyoushouldchange
y
EOF

./photocaml.exe scan

# Print the active user for debugging purposes
id

./photocaml.exe --interface=photocaml --log-level=debug
