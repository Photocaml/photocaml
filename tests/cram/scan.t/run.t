  $ photocaml scan --log-level=info --library-root=../data ../data/album1 2>&1 |
  > cut -f 3- -d\ 
  tocaml.database  INFO Expected/Current schema version 1/0
  tocaml.database  INFO Migrating to schema version 1
  tocaml.database  INFO Provisionning database
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/thumb_DSC_1265.jpg
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/meta_DSC_1265.meta

  $ ls cache/album1/DSC_1265.JPG
  meta_DSC_1265.meta
  thumb_DSC_1265.jpg

Perform a full warmup
  $ photocaml scan --log-level=info --library-root=../data ../data --warmup 2>&1 |
  > cut -f 3- -d\ 
  tocaml.database  INFO Expected/Current schema version 1/1
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/full_DSC_1265.jpg
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/DSC_1265_files

  $ ls cache/album1/DSC_1265.JPG
  DSC_1265.dzi
  DSC_1265_files
  full_DSC_1265.jpg
  meta_DSC_1265.meta
  thumb_DSC_1265.jpg

No caching when calling again
  $ photocaml scan --log-level=info --library-root=../data ../data --warmup
  08.02.23 15:49:07.645 tocaml.database  INFO Expected/Current schema version 1/1
