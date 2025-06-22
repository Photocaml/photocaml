  $ mkdir data
  $ photocaml scan --seed 0 --log-level=info --library-root=../test_library ../test_library/album1 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../test_library/album1/, library folder is ../test_library/
  otocaml.scanner ERROR ../test_library/album1/ does not exist
  otocaml.scanner ERROR ../test_library/album1/ is not the path to a folder of the library ../test_library/

  $ photocaml scan --seed 0 --log-level=info --library-root=../test_library /local_user/album1 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder /local_user/album1/, library folder is ../test_library/
  otocaml.scanner ERROR /local_user/album1/ is not in the library
  otocaml.scanner ERROR /local_user/album1/ is not the path to a folder of the library ../test_library/

  $ photocaml scan --seed 1 --log-level=info --library-root=../test_library ../test_library/local_user/album1 --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../test_library/local_user/album1/, library folder is ../test_library/
         database  INFO Expected/Current schema version 3/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  otocaml.scanner  INFO Found new image with path local_user/album1/DSC_1265.JPG
  l.model.account  INFO Successfully created new user: "local_user"
  aml.model.album  INFO Creating album local_user/album1/
  otocaml.process  INFO Processing file2333 local_user/album1/DSC_1265.JPG
  otocaml.process  INFO Processing file ../test_library/local_user/album1/DSC_1265.JPG

  $ ls cache/*/*
  ls: cache/*/*: No such file or directory
  [1]

Perform a full warmup
  $ photocaml scan --seed 2 --log-level=info --library-root=../test_library --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../test_library/, library folder is ../test_library/
         database  INFO Expected/Current schema version 3/3
  otocaml.scanner  INFO Found known image with path local_user/album1/DSC_1265.JPG

  $ ls cache/*/*
  ls: cache/*/*: No such file or directory
  [1]

  $ tree data
  data
  |-- db.sqlite
  |-- db.sqlite.bak
  `-- users
      `-- B0
          `-- 17
              `-- 00000000-0001-788E-B017-4B0EE21DD15C
                  `-- B6
                      `-- A9
                          `-- 00000000-0003-7964-B6A9-0395460B70A0
                              `-- full.jpeg
  
  8 directories, 3 files

$ code data/db.sqlite

No caching when calling again
  $ photocaml scan --seed 3 --log-level=info --library-root=../test_library ../test_library --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../test_library/, library folder is ../test_library/
         database  INFO Expected/Current schema version 3/3
  otocaml.scanner  INFO Found known image with path local_user/album1/DSC_1265.JPG
