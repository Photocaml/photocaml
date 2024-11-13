  $ mkdir data
  $ photocaml scan --deterministic --log-level=info --library-root=../data ../data/album1 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/album1/, library folder is ../data/
         database  INFO Expected/Current schema version 2/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
  aml.model.album  INFO Creating album ../data/album1/
  album1/
  otocaml.scanner  INFO New share: "96398788-8242-4C7B-88F8-F032FAE0866C" -> album1/
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database

  $ ls cache/*/*
  cache/9A6E08C7-7DCA-4635-8C10-9AAC0D1E8A17/DSC_1265_thumbs.jpg

  $ ls cache/album1/DSC_1265.JPG
  ls: cache/album1/DSC_1265.JPG: No such file or directory
  [1]

Perform a full warmup
  $ photocaml scan --deterministic --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 2/2
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Creating album ../data/album 1/
  album 1/
  otocaml.scanner  INFO New share: "96398788-8242-4C7B-88F8-F032FAE0866C" -> album 1/
            caqti  WARN Dropping cache statement due to error.
  aml.model.album  INFO Creating album ../data/
  ./
  otocaml.scanner  INFO New share: "9A6E08C7-7DCA-4635-8C10-9AAC0D1E8A17" -> ./
  photocaml.cache  INFO Creating "DSC_1265_full.jpg" in cache
  photocaml.cache  INFO Creating "DSC_1265_files" in cache
         database  INFO Provisionning database

  $ ls cache/album1/DSC_1265.JPG
  ls: cache/album1/DSC_1265.JPG: No such file or directory
  [1]

No caching when calling again
  $ photocaml scan --deterministic --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ../data/, library folder is ../data/
         database  INFO Expected/Current schema version 2/2
  aml.model.album  INFO Album already ../data/album1/ in Db
  aml.model.album  INFO Album already ../data/album 1/ in Db
  aml.model.album  INFO Album already ../data/ in Db
         database  INFO Provisionning database
