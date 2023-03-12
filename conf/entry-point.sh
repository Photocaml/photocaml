#!/bin/sh

# Installing dependencies on startup makes the image more lightweight
apk add libev-dev openssl-dev sqlite-dev exiftool imagemagick libgsf-dev \
        libspng-dev openjpeg-dev libexif-dev

./photocaml.exe scan

./photocaml.exe --interface=photocaml
