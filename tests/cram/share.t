  $ photocaml scan --log-level=info 2>&1 |
  > cut -f 3- -d\ 
  tocaml.database  INFO Expected/Current schema version 1/0
  tocaml.database  INFO Migrating to schema version 1
  tocaml.database  INFO Provisionning database
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/thumb_DSC_1265.jpg
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/meta_DSC_1265.meta

  $ photocaml --port=54236 --log-level=info 2>&1
  08.02.23 15:56:48.765                  WARN Current LWT version lacks support for the 'libev' backend. Running this server with the 'select' backend is not recommended due to the large number of file descriptors used. You should check that lwt is built with libev support. See https://github.com/ocsigen/lwt/issues/740
  08.02.23 15:56:48.766                       Running at http://localhost:8000
  08.02.23 15:56:48.766                       Type Ctrl+C to stop
  08.02.23 15:56:48.767      dream.http ERROR Dream.run: exception Unix.Unix_error(Unix.EADDRINUSE, "bind", "")
  08.02.23 15:56:48.767      dream.http ERROR Raised by primitive operation at Lwt_unix.bind in file "src/unix/lwt_unix.cppo.ml", line 1789, characters 52-74
  08.02.23 15:56:48.768      dream.http ERROR Called from Lwt_io.establish_server_generic in file "src/unix/lwt_io.ml", line 1678, characters 4-52
  08.02.23 15:56:48.768      dream.http ERROR Called from Lwt_io.establish_server_with_client_socket in file "src/unix/lwt_io.ml", line 1716, characters 4-88
  08.02.23 15:56:48.768      dream.http ERROR Called from Dream__http__Http.serve_with_details.(fun) in file "src/http/http.ml", line 457, characters 4-99
  08.02.23 15:56:48.768      dream.http ERROR Called from Lwt.Sequential_composition.backtrace_bind.create_result_promise_and_callback_if_ in file "src/core/lwt.ml", line 1912, characters 23-26
  08.02.23 15:56:48.768      dream.http ERROR Re-raised at Dream__http__Http.serve_with_details.(fun) in file "src/http/http.ml", line 444, characters 2-660
  photocaml: internal error, uncaught exception:
             Unix.Unix_error(Unix.EADDRINUSE, "bind", "")
             Raised at Dream__http__Http.serve_with_maybe_https.(fun) in file "src/http/http.ml", line 609, characters 4-13
             Called from Lwt.Sequential_composition.backtrace_catch.create_result_promise_and_callback_if in file "src/core/lwt.ml", line 2085, characters 23-28
             Re-raised at Dream__http__Http.serve_with_maybe_https.(fun) in file "src/http/http.ml", line 481, characters 2-1023
             Re-raised at Lwt.Miscellaneous.poll in file "src/core/lwt.ml", line 3077, characters 20-29
             Called from Lwt_main.run.run_loop in file "src/unix/lwt_main.ml", line 31, characters 10-20
             Called from Lwt_main.run in file "src/unix/lwt_main.ml", line 118, characters 8-13
             Re-raised at Lwt_main.run in file "src/unix/lwt_main.ml", line 124, characters 4-13
             Called from Dream__http__Http.run in file "src/http/http.ml", line 721, characters 4-321
             Re-raised at Dream__http__Http.run in file "src/http/http.ml", line 738, characters 4-13
             Called from Cmdliner_term.app.(fun) in file "cmdliner_term.ml", line 24, characters 19-24
             Called from Cmdliner_eval.run_parser in file "cmdliner_eval.ml", line 34, characters 37-44
  [125]
  $ sleep 1
  $ PID=$!

  $ curl -v http://localhost:54236/share/5F17B4B1-F1B5-492A-A788-6058814DC8B1
  *   Trying 127.0.0.1:8000...
    % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                   Dload  Upload   Total   Spent    Left  Speed
  
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0* connect to 127.0.0.1 port 8000 failed: Connection refused
  *   Trying [::1]:8000...
  * Connected to localhost (::1) port 8000 (#0)
  > GET /share/5F17B4B1-F1B5-492A-A788-6058814DC8B1 HTTP/1.1
  > Host: localhost:8000
  > User-Agent: curl/7.86.0
  > Accept: */*
  > 
  * Empty reply from server
  
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0
  * Closing connection 0
  curl: (52) Empty reply from server
  [52]
100  1104  100  1104    0     0   160k      0 --:--:-- --:--:-- --:--:--  359k
100  1104  100  1104    0     0   149k      0 --:--:-- --:--:-- --:--:--  539k
100  1104  100  1104    0     0   126k      0 --:--:-- --:--:-- --:--:--  359k

  $ kill $PID
  kill: usage: kill [-s sigspec | -n signum | -sigspec] pid | jobspec ... or kill -l [sigspec]
  [1]
j
