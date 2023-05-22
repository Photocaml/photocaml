# docker

debug:
docker run --rm -it <img> bash -il

# commands
vips dzsave in.jpg outname --suffix .jpg[Q=80]
vips dzsave test.jpg test --tile-size=254 --overlap=1 --suffix=".jpg[Q=90]"
magick test.jpg -resize 250x250\> thumb_test.jpg


vips dzsave DSC_0680.JPG DSC_0680 --angle d270 --tile-size 254 --overlap 1 --suffix=.jpg\[Q=80\]

# crashes EINVAl

photocaml: internal error, uncaught exception:
           Unix.Unix_error(Unix.EINVAL, "select", "")
           Raised by primitive operation at Lwt_engine.select#select in file "src/unix/lwt_engine.ml", line 405, characters 26-60
           Called from Lwt_engine.select_based#iter in file "src/unix/lwt_engine.ml", line 346, characters 8-39
           Called from Lwt_main.run.run_loop in file "src/unix/lwt_main.ml", line 41, characters 6-49
           Called from Lwt_main.run in file "src/unix/lwt_main.ml", line 118, characters 8-13
           Re-raised at Lwt_main.run in file "src/unix/lwt_main.ml", line 124, characters 4-13
           Called from Dream__http__Http.run in file "src/http/http.ml", line 721, characters 4-321
           Re-raised at Dream__http__Http.run in file "src/http/http.ml", line 738, characters 4-13
           Called from Cmdliner_term.app.(fun) in file "cmdliner_term.ml", line 24, characters 19-24
           Called from Cmdliner_eval.run_parser in file "cmdliner_eval.ml", line 34, characters 37-44

From https://github.com/ocsigen/lwt/issues/222 :

> Please update the manual to mention that if you see an Invalid argument' onUnix.> select' it means that this 1024 file descriptor limit was exceeded:
> "libev is used by default on Unix, because it supports any number of file > descriptors while Unix.select supports only 1024 at most, and is also much > more efficient. "
>
> Background:
>
> Just hit the problem described here with Ocsigenserver: http://blog.mashape.> com/scaling-up-api-proxy-ocaml/:
> Mar 11 16:18:04: main: Fatal - select(): Invalid argument
>
> (and sometimes it would fail with Unix_error 12, which would be ENOMEM).
>
> The problem was that lwt wasn't built with libev, and it falled back to Unix.> select.
> If you google for EINVAL on select you usually see that the timeout argument > might be wrong, but that was not my case.
> OCaml's Unix.select also fails with EINVAL if the maximum file descriptor > number exceeds FD_SET_SIZE (1024 on Linux), which I found out by looking at > its source code.
>
> I was running my app inside a Docker container, where the default ulimit -n is > 1048576, so although ocsigen would only accept 350 connections by default, > some file descriptor numbers would exceed 1024 (even if it didn't actually try > to poll more than 1024 at a time), and cause this error.
>
> Switching to libev solved all these problems.



I bumped into that issue using Lwt 5.6.1. Is it supposed to be fixed ?
Looking at the changelog some debug flags were added but it was not fixed, so it should probably be reopened.

Indeed, when running `LWT_DISCOVER_ARGUMENTS=--verbose opam reinstall lwt --verbose` I got:
```
- (cd _build/default/src/unix && config/discover.exe)
- libev ............................... unavailable
```

I am working on a Mac M1 with opam `2.1.3`, lwt `5.6.1`, conf-libev `4-12` and libev was installed with homebrew.
Running  `LWT_DISCOVER_ARGUMENTS="--use-libev true --verbose"  opam reinstall conf-libev lwt --verbose` solved the issue, it still lists libev as unavailable.


# benchmark
wrk ?
