This test will be relevant once we introduce new migrations
Migrate v1 --> vX
  $ cp data/db.sqlite.v1 data/db.sqlite
  $ chmod a+w data/db.sqlite

  $ photocaml scan --seed 0 --log-level=info library 2>&1 |
  > cut -f 3- -d\ | grep --invert-match 'libev'
  otocaml.scanner  INFO Scanning folder library/, library folder is ./library/
         database  INFO Expected/Current schema version 1/1
  otocaml.scanner  INFO Found known image with path test_user/album1/DSC_1265.JPG


  $ photocaml scan --log-level=info library 2>&1 |
  > cut -f 3- -d \ | grep schema 
         database  INFO Expected/Current schema version 1/1

  $ ls data/db.sqlite.bak
  ls: data/db.sqlite.bak: No such file or directory
  [1]

Items are correctly transferred
  $ sqlite3 data/db.sqlite.v1 <<EOF
  > SELECT rowid, name, hex(uuid) FROM items;
  > SELECT * FROM items_of_album;
  > EOF
  1|DSC_1265.JPG|0198808DE6E17379AB6562FA745F9B56
  1|1

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT id, name, hex(uuid) FROM items;
  > SELECT * FROM items_of_album;
  > EOF
  1|DSC_1265.JPG|0198808DE6E17379AB6562FA745F9B56
  1|1

Albums v2 have a new uuid field
  $ sqlite3 data/db.sqlite <<EOF
  > SELECT name,hex(uuid) FROM albums;
  > EOF
  album1|0198808DE66F7763942F7659206DD4AD

  $ sqlite3 data/db.sqlite.v1 .schema >schema_v1.sql
  $ sqlite3 data/db.sqlite .schema >schema_v2.sql

  $ diff schema_v1.sql schema_v2.sql
