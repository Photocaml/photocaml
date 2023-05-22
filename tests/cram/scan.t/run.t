  $ mkdir data
  $ photocaml scan --log-level=info --library-root=../data ../data/album1 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/album1/, library folder is ../data/
         database  INFO Expected/Current schema version 2/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
  aml.model.album  INFO Creating album ../data/album1/
  album1/
  otocaml.scanner  INFO New share: "22D2B1F2-DFD6-49A8-A028-11206DA01EDF" -> album1/
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database

  $ ls cache/*/*
  cache/59ED0B8E-C899-4287-915A-8B7BE8BFA062/DSC_1265_thumbs.jpg

  $ ls cache/album1/DSC_1265.JPG
  ls: cache/album1/DSC_1265.JPG: No such file or directory
  [1]

Perform a full warmup
  $ photocaml scan --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 2/2
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Creating album ../data/
  ./
  otocaml.scanner  INFO New share: "43E66367-B04C-490D-8B8D-E8EC5815512F" -> ./
  photocaml.cache  INFO Creating "DSC_1265_full.jpg" in cache
  photocaml.cache  INFO Creating "DSC_1265_files" in cache
         database  INFO Provisionning database

  $ ls cache/album1/DSC_1265.JPG
  ls: cache/album1/DSC_1265.JPG: No such file or directory
  [1]

No caching when calling again
  $ photocaml scan --log-level=info --library-root=../data ../data --warmup
  22.05.23 17:44:26.904 otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
  22.05.23 17:44:26.906        database  INFO Expected/Current schema version 2/2
  22.05.23 17:44:26.906 aml.model.album  INFO Album already ../data/album1/ in Db
  22.05.23 17:44:26.907 aml.model.album  INFO Album already ../data/ in Db
  22.05.23 17:44:26.907        database  INFO Provisionning database
