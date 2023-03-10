#!/bin/sh

apk add libev-dev openssl-dev sqlite-dev exiftool imagemagick libgsf-dev \
        libspng-dev openjpeg-dev libexif-dev

if [ ! -f "data/db.sqlite" ]; then
    ./photocaml.exe scan
fi

./photocaml.exe --interface=photocaml
