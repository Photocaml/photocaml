#!/bin/sh

alias curl="curl --referer \"http://localhost:7531\" --cookie-jar cook --cookie cook --no-progress-meter --retry 5 --retry-delay 1 --retry-connrefused 2>/dev/null"

alias logcat="cat log | cut -f 2- -d:"
