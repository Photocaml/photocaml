#!/bin/sh

if [ ! -f "data/db.sqlite" ]; then
    ./photocaml.exe scan
fi

./photocaml.exe --interface=photocaml
