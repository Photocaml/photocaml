  $ source ../../helpers/helpers.sh

  $ mkdir data

  $ photocaml scan --seed 1 --library-root=../test_library ../test_library/local_user >/dev/null 2>&1 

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
  $ photocaml --seed 3 --port=7531 --no-tls --library-root=../test_library --log-level=info >log 2>&1 & 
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

Add a comment 
  $ curl http://localhost:7531/api/token -w %header{'X-CSRF-Token'} >token
  $ curl http://localhost:7531/api/comment/post \
  > -d "dream.csrf=$(cat token)&f_body=pouet&f_album_key=00000000-0001-70DC-A49F-961B6427C69B&f_share_key=&f_image_key=00000000-0002-77BA-8FDD-884F3EEA369A&f_username=local_user"

Get the comment s
  $ curl http://localhost:7531/api/album/00000000-0001-70DC-A49F-961B6427C69B/comments \
  [{"uuid":"00000000-0003-76E1-BF57-43139657E25F","item_uuid":"00000000-0002-77BA-8FDD-884F3EEA369A","kind":["Text"],"reaction":"","text":"pouet","username":"local_user","editor":true}]
Stop the server and wait for all processing to finish
  $ kill $PID && wait $PID

  $ find ../test_library -name "*.jpg" -o -name "*.JPG" | sort
  ../test_library/local_user/My testDevice/DSC_2294.jpg
  ../test_library/local_user/album1/DSC_1265.JPG

Subsequent scans should not consider the image as new
  $ photocaml scan --seed 4 --log-level=info --library-root=../test_library ../test_library/local_user 2>&1 |
  > cut -f 3- -d\ | grep -v 'libev' | grep 'Found' | sort
  otocaml.scanner  INFO Found known image with path local_user/My testDevice/DSC_2294.jpg
  otocaml.scanner  INFO Found known image with path local_user/album1/DSC_1265.JPG

  $ logcat
                        Running at http://localhost:7531
                        Type Ctrl+C to stop
     dream.logger  INFO REQ 1 GET /api/token
         database  INFO REQ 1 Expected/Current schema version 1/1
  -crypto-rng-lwt  WARN REQ 1 Mirage_crypto_rng.default_generator has already been set (but not via Mirage_crypto_rng_lwt.initialize). Please check that this is intentional
     dream.logger  INFO REQ 2 POST /api/user/signin
     dream.logger  INFO REQ 3 GET /api/token
     dream.logger  INFO REQ 4 POST /api/device-upload
  caml.api.device  INFO REQ 4 Device name: "testDevice" and id: 95d46420-03c2-5289-8d90-cd5fb2f7378c
  caml.api.device  INFO REQ 4 Create new device album "testDevice"
  aml.model.image  INFO REQ 4 Inserting items_of_album 2 2
  aml.model.image  INFO REQ 4 New row: 2
     dream.logger  INFO REQ 5 GET /api/token
     dream.logger  INFO REQ 6 POST /api/comment/post
     dream.logger  INFO REQ 7 GET /api/album/00000000-0001-70DC-A49F-961B6427C69B/comments
  aml.server_main  INFO Waiting for tasks to finish before exiting. (1 remaining)
  l.process_queue  INFO 0 tasks remaining
  aml.server_main  INFO All tasks finished.

  $ find .. -name "*.jpg"  -name "*.jpeg" -o -name "*.JPG" | sort
  ../test_library/local_user/album1/DSC_1265.JPG
  ../upload.t/DSC_2294.JPG

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT rowid, name, hex(uuid) FROM albums;
  > EOF
  1|album1|000000000002788EB0174B0EE21DD15C
  2|My testDevice|00000000000170DCA49F961B6427C69B

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT rowid, filename, hex(uuid) FROM items;
  > EOF
  1|DSC_1265.JPG|0000000000037964B6A90395460B70A0
  2|DSC_2294.jpg|00000000000277BA8FDD884F3EEA369A

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT rowid, account_id, text FROM comments;
  > EOF
  1|1|pouet
