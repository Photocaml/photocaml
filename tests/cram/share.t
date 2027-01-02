  $ source ../helpers/helpers.sh
  $ mkdir data
  $ photocaml scan --seed 0 --log-level=info --library-root=test_library 2>&1 |
  > cut -f 2- -d:
   Scanning folder test_library/, library folder is test_library/
   Expected/Current schema version 1/0
   Migrating schema to version 1
   Found new image with path local_user/album1/DSC_1265.JPG
   Successfully created new user: "local_user"
   Creating album local_user/album1/
   Processing image local_user/album1/DSC_1265.JPG
   0 tasks remaining

  $ photocaml db list-shares
  Share key:	Album name:
  FA88B5D4-BF94-4D42-8C6F-0656BBAC42E8	album1

  $ photocaml --seed 1 --port=54236 --no-tls --log-level=info >log 2>&1 &
  $ PID=$!

The absence of error is enough to check that the page exists.
  $ curl http://localhost:54236/share/FA88B5D4-BF94-4D42-8C6F-0656BBAC42E8 \
  > --retry 5 --retry-delay 1 --retry-connrefused >/dev/null

  $ kill $PID >/dev/null
  $ wait $PID
  [143]

  $ logcat
   Starting Photocaml
   Expected/Current schema version 1/1
