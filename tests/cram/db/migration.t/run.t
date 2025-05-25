
Migrate v1 --> v2
  $ cp data/db.sqlite.v1 data/db.sqlite
  $ chmod a+w data/db.sqlite

  $ photocaml scan --deterministic --log-level=info library 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder library/, library folder is ./library/
         database  INFO Expected/Current schema version 3/1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  aml.model.album  INFO Album already library/album1/ in Db
  aml.model.album  INFO Album already library/ in Db
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database


  $ photocaml scan --log-level=info library 2>&1 |
  > cut -f 3- -d \ | grep schema 
         database  INFO Expected/Current schema version 3/3

  $ ls data/db.sqlite.bak
  data/db.sqlite.bak

Items are correctly transferred
  $ sqlite3 data/db.sqlite.v1 <<EOF
  > SELECT rowid, name FROM items;
  > SELECT * FROM images_of_album;
  > EOF
  1|DSC_1265
  1|2FFE362B-1DE9-410F-987B-2CF0C46CF456

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT id, name FROM items;
  > SELECT * FROM items_of_album;
  > EOF
  1|DSC_1265
  1|2FFE362B-1DE9-410F-987B-2CF0C46CF456

Albums v2 have a new uuid field
  $ sqlite3 data/db.sqlite <<EOF
  > SELECT name,uuidv7 FROM albums;
  > EOF
  album1|00000000-0001-7523-AAE6-1F7B6DCDCA22
  library|00000000-0002-7EC1-95C2-F2B156F4F0C8

  $ sqlite3 data/db.sqlite.v1 .schema >schema_v1.sql
  $ sqlite3 data/db.sqlite .schema >schema_v2.sql

  $ diff schema_v1.sql schema_v2.sql
  9,23d8
  < CREATE TABLE items (
  <       key VARCHAR(255) UNIQUE PRIMARY KEY,
  <       name VARCHAR(255),
  <       source_path VARCHAR(255),
  <       path_in_library VARCHAR(255),
  <       st_size INT,
  <       st_mtime FLOAT,
  <       st_ctime FLOAT,
  <       metadata BLOB);
  < CREATE TABLE albums (
  <       id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
  <       name VARCHAR(255),
  <       description TEXT,
  <       source_path VARCHAR(255),
  <       path_in_library VARCHAR(255));
  25,31c10,15
  < CREATE TABLE images_of_album (
  <       album_id INTEGER,
  <       image_key VARCHAR(255),
  <       FOREIGN KEY(album_id) REFERENCES albums(id)
  <       FOREIGN KEY(image_key) REFERENCES items(key));
  < CREATE TABLE shares (
  <       key VARCHAR(255) NOT NULL PRIMARY KEY,
  ---
  > CREATE TABLE tags (
  >       id INTEGER PRIMARY KEY,
  >       name VARCHAR(255) UNIQUE);
  > CREATE TABLE IF NOT EXISTS "shares" (
  >       id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
  >       key VARCHAR(255) UNIQUE,
  36c20,54
  < CREATE TABLE comments (
  ---
  > CREATE TABLE IF NOT EXISTS "items_of_album" (
  >       album_id INTEGER,
  >       item_key VARCHAR(255),
  >       FOREIGN KEY(album_id) REFERENCES albums(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE,
  >       FOREIGN KEY(item_key) REFERENCES items(key)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE);
  > CREATE TABLE tags_of_items (
  >       item_id INTEGER,
  >       tag_id INTEGER,
  >       score FLOAT,
  >       box_xmin FLOAT,
  >       box_ymin FLOAT,
  >       box_xmax FLOAT,
  >       box_ymax FLOAT,
  >       UNIQUE
  >         (item_id,tag_id,score,box_xmin,box_ymin,box_xmax,box_ymax)
  >         ON CONFLICT IGNORE,
  >       FOREIGN KEY(item_id) REFERENCES items(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE,
  >       FOREIGN KEY(tag_id) REFERENCES tags(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE);
  > CREATE INDEX tags_of_items_item_id_index
  >         ON tags_of_items(item_id) ;
  > CREATE INDEX items_of_album_tag_id_index
  >         ON tags_of_items(tag_id) ;
  > CREATE INDEX items_of_album_album_id_index
  >         ON items_of_album(album_id) ;
  > CREATE INDEX items_of_album_item_key_index
  >         ON items_of_album(item_key) ;
  > CREATE TABLE IF NOT EXISTS "comments" (
  42a61
  >       account_id INTEGER DEFAULT NULL,
  44c63,100
  <       FOREIGN KEY(item_key) REFERENCES items(key));
  ---
  >       FOREIGN KEY(item_key) REFERENCES items(key)
  >       FOREIGN KEY(account_id) REFERENCES accounts(id));
  > CREATE TABLE IF NOT EXISTS "albums" (
  >       id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
  >       uuidv7 BLOB UNIQUE NOT NULL,
  >       owner_id INTEGER,
  >       name VARCHAR(255),
  >       description TEXT,
  >       source_path VARCHAR(255),
  >       path_in_library VARCHAR(255),
  >       FOREIGN KEY(owner_id) REFERENCES accounts(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE);
  > CREATE TABLE IF NOT EXISTS "items" (
  >       id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
  >       key BLOB UNIQUE NOT NULL,
  >       name VARCHAR(255),
  >       source_path VARCHAR(255),
  >       path_in_library VARCHAR(255),
  >       st_size INT,
  >       st_mtime FLOAT,
  >       st_ctime FLOAT,
  >       metadata BLOB);
  > CREATE TABLE accounts (
  >       id INTEGER PRIMARY KEY,
  >       active BOOLEAN DEFAULT true,
  >       username VARCHAR(255) UNIQUE,
  >       password BLOB,
  >       email VARCHAR(255) DEFAULT NULL UNIQUE,
  >       email_verified FLOAT DEFAULT NULL,
  >       date_created FLOAT,
  >       quota_mb INTEGER DEFAULT 4096 );
  > CREATE INDEX albums_owner_id_index
  >             ON albums(owner_id) ;
  > CREATE INDEX items_key_index
  >             ON items(key) ;
  > CREATE INDEX albums_uuidv7_index
  >             ON albums(uuidv7) ;
  [1]
