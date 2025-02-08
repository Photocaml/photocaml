  $ photocaml scan --deterministic --log-level=info --library-root=data 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ./, library folder is data/
         database  INFO Expected/Current schema version 2/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
  aml.model.album  INFO Creating album data/album1/
  album1/
  otocaml.scanner  INFO New share: "233522CA-CD6D-4B1F-A6EA-D0D45385190F" -> album1/
  aml.model.album  INFO Creating album data/
  ./
  otocaml.scanner  INFO New share: "C1BEC8F0-F456-41F2-82D5-8F766842F965" -> ./
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database

  $ photocaml --single --deterministic --port=54236 --log-level=info 2>&1 &
  08.02.25 22:08:41.536      dream.http  WARN Dream.run: ~adjust_terminal is deprecated
  08.02.25 22:08:41.536                       Running at http://localhost:54236
  08.02.25 22:08:41.536                       Type Ctrl+C to stop
  08.02.25 22:08:42.536    dream.logger  INFO REQ 1 GET /share/5F17B4B1-F1B5-492A-A788-6058814DC8B1 ::1:33882 fd 6 curl/8.12.0
  08.02.25 22:08:42.536        database  INFO REQ 1 Expected/Current schema version 2/2
  08.02.25 22:08:42.536 aml.server_main  INFO REQ 1 One-shot mode, shutting down after the first request.
  08.02.25 22:08:42.536 -crypto-rng-lwt  WARN REQ 1 Mirage_crypto_rng.default_generator has already been set (but not via Mirage_crypto_rng_lwt.initialize). Please check that this is intentional

  $ sleep 1

  $ curl -v http://localhost:54236/share/5F17B4B1-F1B5-492A-A788-6058814DC8B1
  * Host localhost:54236 was resolved.
  * IPv6: ::1
  * IPv4: 127.0.0.1
    % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                   Dload  Upload   Total   Spent    Left  Speed
    0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0*   Trying [::1]:54236...
  * Connected to localhost (::1) port 54236
  * using HTTP/1.x
  > GET /share/5F17B4B1-F1B5-492A-A788-6058814DC8B1 HTTP/1.1
  > Host: localhost:54236
  > User-Agent: curl/8.12.0
  > Accept: */*
  > 
  * Request completely sent off
  * Empty reply from server
    0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0
  * shutting down connection #0
  curl: (52) Empty reply from server
  [52]
100  1104  100  1104    0     0   160k      0 --:--:-- --:--:-- --:--:--  359k
100  1104  100  1104    0     0   149k      0 --:--:-- --:--:-- --:--:--  539k
100  1104  100  1104    0     0   126k      0 --:--:-- --:--:-- --:--:--  359k

