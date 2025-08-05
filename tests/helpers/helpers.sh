#!/bin/sh

alias curl="curl --cookie-jar cook --cookie cook --no-progress-meter"

alias logcat="cat log | cut -f 3- -d ' '| cut -f -3 -d ':'  | grep --invert-match 'μs' | grep --invert-match 'libev'"
