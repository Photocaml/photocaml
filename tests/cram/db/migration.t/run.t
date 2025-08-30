This test will be relevant once we introduce new migrations
Migrate v1 --> vX
  $ cp data/db.sqlite.v1 data/db.sqlite
  $ chmod a+w data/db.sqlite

  $ photocaml scan --seed 0 --log-level=info library 2>&1 |
  > cut -f 3- -d\ | grep -v 'libev'
  otocaml.scanner  INFO Scanning folder library/, library folder is ./library/
         database  INFO Expected/Current schema version 1/1
  otocaml.scanner  INFO Found known image with path test_user/album1/DSC_1265.JPG


  $ photocaml scan --log-level=info library 2>&1 |
  > cut -f 3- -d \ | grep schema 
         database  INFO Expected/Current schema version 1/1

$ ls data/db.sqlite.bak

Items are correctly transferred
  $ sqlite3 data/db.sqlite.v1 <<EOF
  > SELECT rowid, filename, hex(uuid) FROM items;
  > SELECT album_id, item_id FROM items_of_album;
  > EOF
  1|DSC_1265.JPG|000000000001778B9D03272EED924A12
  1|1

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT id, filename, hex(uuid) FROM items;
  > SELECT album_id, item_id FROM items_of_album;
  > EOF
  1|DSC_1265.JPG|000000000001778B9D03272EED924A12
  1|1

Albums v2 have a new uuid field
  $ sqlite3 data/db.sqlite <<EOF
  > SELECT name,hex(uuid) FROM albums;
  > EOF
  album1|00000000000276F3B1DFC2BB2F0C8352

  $ sqlite3 data/db.sqlite.v1 .schema >schema_v1.sql
  $ sqlite3 data/db.sqlite .schema >schema_v2.sql

  $ diff schema_v1.sql schema_v2.sql
