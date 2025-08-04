  $ source ../../helpers/helpers.sh

  $ mkdir data

  $ photocaml scan --seed 1 --library-root=../test_library ../test_library/local_user

Set the local user password for api access
  $ photocaml db create-account --seed 2 <<'EOF'
  > local_user
  > iamagreatsecurepassword
  > y
  > EOF
  Enter username (min 3 characters)
  Enter password (min 16 characters)
  Error: User already exists. Do you want to change her password ? [y/N]
  User "local_user" password changed.

Start the server
  $ photocaml --seed 3 --port=7531 --library-root=../test_library --log-level=info >log 2>&1 & 
  $ PID=$!

Sign in
  $ curl http://localhost:7531/api/token -w %header{'X-CSRF-Token'} >token
  $ curl http://localhost:7531/api/user/signin \
  > -d "dream.csrf=$(cat token)&f_username=local_user&f_password=iamagreatsecurepassword"

Send image via device sync
  $ curl http://localhost:7531/api/token -w %header{'X-CSRF-Token'} >token
  $ curl http://localhost:7531/api/device-upload \
  > -H "X-CSRF-Token: $(cat token)" \
  > -F device_name=testDevice -F device_id=95d46420-03c2-5289-8d90-cd5fb2f7378c -F upload=@DSC_2294.JPG 


  $ tree ../test_library
  ../test_library
  `-- local_user
      |-- My\ testDevice
      |   `-- DSC_2294.jpg
      `-- album1
          `-- DSC_1265.JPG -> ../../../../../../../../default/tests/cram/test_library/local_user/album1/DSC_1265.JPG
  
  4 directories, 2 files

Stop the server
  $ kill $PID && wait $PID

FIXME a subsequent scan should not consider the image as new
  $ photocaml scan --seed 4 --log-level=info --library-root=../test_library ../test_library/local_user 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../test_library/local_user/, library folder is ../test_library/
         database  INFO Expected/Current schema version 3/3
  otocaml.scanner  INFO Found known image with path local_user/album1/DSC_1265.JPG
  otocaml.scanner  INFO Found new image with path local_user/My testDevice/DSC_2294.jpg
  aml.model.album  INFO Creating album local_user/My testDevice/
  otocaml.scanner  INFO Processing image local_user/My testDevice/DSC_2294.jpg
  l.process_queue  INFO 0 tasks remaining

FIXME there is a sql error when updating the image in the database...
  $ cat log | cut -f 3- -d ' '| cut -f -3 -d ':'  | grep --invert-match 'μs'
                   WARN Current LWT version lacks support for the 'libev' backend. Running this server with the 'select' backend is not recommended due to the ge number of file descriptors used. You should check that lwt is built with libev support. See https://github.com/ocsigen/lwt/issues/740
                        Running at http://localhost:7531
                        Type Ctrl+C to stop
     dream.logger  INFO REQ 1 GET /api/token ::1
         database  INFO REQ 1 Expected/Current schema version 3/3
  -crypto-rng-lwt  WARN REQ 1 Mirage_crypto_rng.default_generator has already been set (but not via Mirage_crypto_rng_lwt.initialize). Please check that this is intentional
     dream.logger  INFO REQ 2 POST /api/user/signin ::1
     dream.logger  INFO REQ 3 GET /api/token ::1
     dream.logger  INFO REQ 4 POST /api/device-upload ::1
  caml.api.device  INFO REQ 4 Device name: "testDevice" and id: 95d46420-03c2-5289-8d90-cd5fb2f7378c
  caml.api.device  INFO REQ 4 Create new device album "testDevice"
  aml.model.image  INFO REQ 4 Inserting items_of_album 2 2
  aml.model.image  INFO REQ 4 New row: 2
  aml.server_main  INFO Waiting for tasks to finish before exiting. (1 remaining)
  caml.api.common ERROR Request to <sqlite3:data/db.sqlite> failed: Sqlite3.prepare
  l.process_queue  INFO 0 tasks remaining
  aml.server_main  INFO All tasks finished.

  $ tree ..
  ..
  |-- test_library
  |   `-- local_user
  |       |-- My\ testDevice
  |       |   `-- DSC_2294.jpg
  |       `-- album1
  |           `-- DSC_1265.JPG -> ../../../../../../../../default/tests/cram/test_library/local_user/album1/DSC_1265.JPG
  `-- upload.t
      |-- DSC_2294.JPG -> ../../../../../../default/tests/cram/upload.t/DSC_2294.JPG
      |-- cook
      |-- data
      |   |-- db.sqlite
      |   |-- db.sqlite.bak
      |   `-- users
      |       `-- BC
      |           `-- 7D
      |               `-- 00000000-0001-7FB5-BC7D-C9EC00F056EF
      |                   |-- 8F
      |                   |   `-- DD
      |                   |       `-- 00000000-0002-77BA-8FDD-884F3EEA369A
      |                   |           `-- full.jpeg
      |                   |-- A1
      |                   |   `-- 5A
      |                   |       `-- 00000000-0002-7BB6-A15A-025DBD4F8C51
      |                   |           `-- full.jpeg
      |                   `-- B6
      |                       `-- A9
      |                           `-- 00000000-0003-7964-B6A9-0395460B70A0
      |                               `-- full.jpeg
      |-- log
      `-- token
  
  20 directories, 11 files

