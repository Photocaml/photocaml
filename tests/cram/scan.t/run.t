  $ MEMTRACE=/Users/ulysse/tmp/photocaml/trace.ctf photocaml scan data/album1 2>&1 |
  > cut -f 3- -d\ 
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/thumb_DSC_1265.jpg
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/meta_DSC_1265.meta

  $ tree cache
  cache
  `-- album1
      `-- DSC_1265.JPG
          |-- meta_DSC_1265.meta
          `-- thumb_DSC_1265.jpg
  
  2 directories, 2 files

Perform a full warmup
  $ MEMTRACE=/Users/ulysse/tmp/photocaml/trace.ctf photocaml scan --warmup 2>&1 |
  > cut -f 3- -d\ 
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/full_DSC_1265.jpg
  photocaml.cache  INFO Creating cache/album1/DSC_1265.JPG/DSC_1265_files

No caching when calling again
  $ MEMTRACE=/Users/ulysse/tmp/photocaml/trace.ctf photocaml scan --warmup
