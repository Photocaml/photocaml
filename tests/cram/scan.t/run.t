  $ mkdir data
  $ photocaml scan --seed 0 --log-level=info --library-root=../data ../data/album1 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/album1/, library folder is ../data/
         database  INFO Expected/Current schema version 3/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  aml.model.album  INFO Creating album ../data/album1/
  album1/
  otocaml.scanner  INFO New share: "6F923D6F-6809-4DF1-8EC1-E2D224106974" -> album1/
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database

  $ ls cache/*/*
  cache/00000000-0002-7DFB-B753-81143493D387/DSC_1265_thumbs.jpg


Perform a full warmup
  $ photocaml scan --seed 1 --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 3/3
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Creating album ../data/
  ./
  otocaml.scanner  INFO New share: "FA193590-10D5-4260-BAC8-1097BE3D7B5F" -> ./
  photocaml.cache  INFO Creating "DSC_1265_full.jpg" in cache
  photocaml.cache  INFO Creating "DSC_1265_files" in cache
         database  INFO Provisionning database



No caching when calling again
  $ photocaml scan --seed 2 --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 3/3
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Album already ../data/ in Db
         database  INFO Provisionning database
