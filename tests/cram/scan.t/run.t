  $ mkdir data
  $ photocaml scan --deterministic --log-level=info --library-root=../data ../data/album1 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/album1/, library folder is ../data/
         database  INFO Expected/Current schema version 3/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  aml.model.album  INFO Creating album ../data/album1/
  album1/
  otocaml.scanner  INFO New share: "233522CA-CD6D-4B1F-A6EA-D0D45385190F" -> album1/
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database

  $ ls cache/*/*
  cache/C1BEC8F0-F456-41F2-82D5-8F766842F965/DSC_1265_thumbs.jpg


Perform a full warmup
  $ photocaml scan --deterministic --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 3/3
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Creating album ../data/
  ./
  otocaml.scanner  INFO New share: "233522CA-CD6D-4B1F-A6EA-D0D45385190F" -> ./
            caqti  WARN Dropping cache statement due to error.
  photocaml.cache  INFO Creating "DSC_1265_full.jpg" in cache
  photocaml.cache  INFO Creating "DSC_1265_files" in cache
         database  INFO Provisionning database



No caching when calling again
  $ photocaml scan --deterministic --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 3/3
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Album already ../data/ in Db
         database  INFO Provisionning database
