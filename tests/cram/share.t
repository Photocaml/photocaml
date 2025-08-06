  $ source ../helpers/helpers.sh
  $ mkdir data
  $ photocaml scan --seed 0 --log-level=info --library-root=test_library 2>&1 |
  > cut -f 3- -d\ | grep --invert-match 'libev'
  otocaml.scanner  INFO Scanning folder test_library/, library folder is test_library/
         database  INFO Expected/Current schema version 3/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  otocaml.scanner  INFO Found new image with path local_user/album1/DSC_1265.JPG
  l.model.account  INFO Successfully created new user: "local_user"
  aml.model.album  INFO Creating album local_user/album1/
  otocaml.scanner  INFO Processing image local_user/album1/DSC_1265.JPG
  l.process_queue  INFO 0 tasks remaining

  $ photocaml db list-shares
  Share key:	Album name:
  6F923D6F-6809-4DF1-8EC1-E2D224106974	album1

  $ photocaml --seed 1 --port=54236 --log-level=info >log 2>&1 & 
  $ PID=$!

FIXME: we cannot print the output here since Dream's csrf token is still random
in seeded mode. The absence of error is enough to check that the page exists.
  $ curl http://localhost:54236/share/6F923D6F-6809-4DF1-8EC1-E2D224106974 \
  > --retry 50 --retry-delay 1 --retry-connrefused >/dev/null 2>&1 

  $ kill $PID && wait $PID
  $ logcat
                        Running at http://localhost:54236
                        Type Ctrl+C to stop
     dream.logger  INFO REQ 1 GET /share/6F923D6F-6809-4DF1-8EC1-E2D224106974 ::1
         database  INFO REQ 1 Expected/Current schema version 3/3
  -crypto-rng-lwt  WARN REQ 1 Mirage_crypto_rng.default_generator has already been set (but not via Mirage_crypto_rng_lwt.initialize). Please check that this is intentional
     dream.router ERROR REQ 1 Dream.param: missing path parameter "item_key"
  photocaml.share  INFO REQ 1 Found images: "DSC_1265.JPG"
  aml.server_main  INFO Waiting for tasks to finish before exiting. (0 remaining)
  aml.server_main  INFO All tasks finished.
