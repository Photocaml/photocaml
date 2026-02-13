  $ mkdir data
  $ photocaml scan --seed 0 --log-level=info --library-root=../test_library ../test_library/album1 2>&1 |
  > cut -f 2- -d: 
   Scanning folder ../test_library/album1/, library folder is ../test_library/
   ../test_library/album1/ does not exist
   ../test_library/album1/ is not the path to a folder of the library ../test_library/

  $ photocaml scan --seed 0 --log-level=info --library-root=../test_library /local_user/album1 2>&1 |
  > cut -f 2- -d: 
   Scanning folder /local_user/album1/, library folder is ../test_library/
   /local_user/album1/ is not in the library
   /local_user/album1/ is not the path to a folder of the library ../test_library/

  $ photocaml scan --seed 1 --log-level=info --library-root=../test_library ../test_library/local_user/album1 --warmup 2>&1 |
  > cut -f 2- -d: 
   Scanning folder ../test_library/local_user/album1/, library folder is ../test_library/
   Expected/Current schema version 1/0
   Migrating schema to version 1
   Found new image with path local_user/album1/DSC_1265.JPG
   Successfully created new user: "local_user"
   Creating album local_user/album1/
   Processing image local_user/album1/DSC_1265.JPG
   0 tasks remaining

  $ find cache -name "*.jpeg"
  cache/8C/E3/00000000-0003-7155-8CE3-4E6136DF7689/thumb.jpeg

  $ find data -name "*.jpeg"
  data/users/A6/0F/00000000-0001-7E90-A60F-7197C6CC7146/8C/E3/00000000-0003-7155-8CE3-4E6136DF7689/full.jpeg

Perform a full warmup
FIXME, this is not possible yet
  $ photocaml scan --seed 2 --log-level=info --library-root=../test_library --warmup 2>&1 |
  > cut -f 2- -d: 
   Scanning folder ../test_library/, library folder is ../test_library/
   Expected/Current schema version 1/1
   Found known image with path local_user/album1/DSC_1265.JPG

  $ find cache -name "*.jpeg"
  cache/8C/E3/00000000-0003-7155-8CE3-4E6136DF7689/thumb.jpeg
  $ find data -name "*.jpeg"
  data/users/A6/0F/00000000-0001-7E90-A60F-7197C6CC7146/8C/E3/00000000-0003-7155-8CE3-4E6136DF7689/full.jpeg

$ code data/db.sqlite

No caching when calling again
  $ photocaml scan --seed 3 --log-level=info --library-root=../test_library ../test_library --warmup 2>&1 |
  > cut -f 2- -d: 
   Scanning folder ../test_library/, library folder is ../test_library/
   Expected/Current schema version 1/1
   Found known image with path local_user/album1/DSC_1265.JPG
