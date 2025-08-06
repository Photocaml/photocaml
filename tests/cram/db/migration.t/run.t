
Migrate v1 --> vX
  $ cp data/db.sqlite.v1 data/db.sqlite
  $ chmod a+w data/db.sqlite

  $ photocaml scan --seed 0 --log-level=info library 2>&1 |
  > cut -f 3- -d\ | grep --invert-match 'libev'
  otocaml.scanner  INFO Scanning folder library/, library folder is ./library/
         database  INFO Expected/Current schema version 3/1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  otocaml.scanner  INFO Found new image with path album1/DSC_1265.JPG
  otocaml.scanner ERROR Invalid item path album1/DSC_1265.JPG


  $ photocaml scan --log-level=info library 2>&1 |
  > cut -f 3- -d \ | grep schema 
         database  INFO Expected/Current schema version 3/3

  $ ls data/db.sqlite.bak
  data/db.sqlite.bak

Items are correctly transferred
  $ sqlite3 data/db.sqlite.v1 <<EOF
  > SELECT rowid, name, key FROM items;
  > SELECT * FROM images_of_album;
  > EOF
  1|DSC_1265|2FFE362B-1DE9-410F-987B-2CF0C46CF456
  1|2FFE362B-1DE9-410F-987B-2CF0C46CF456

  $ sqlite3 data/db.sqlite <<EOF
  > SELECT id, name, uuid FROM items;
  > SELECT * FROM items_of_album;
  > EOF
  1||2FFE362B-1DE9-410F-987B-2CF0C46CF456
  1|1

Albums v2 have a new uuid field
  $ sqlite3 data/db.sqlite <<EOF
  > SELECT name,hex(uuid) FROM albums;
  > EOF
  album1|000000000001778B9D03272EED924A12
  library|00000000000276F3B1DFC2BB2F0C8352

  $ sqlite3 data/db.sqlite.v1 .schema >schema_v1.sql
  $ sqlite3 data/db.sqlite .schema >schema_v2.sql

  $ diff schema_v1.sql schema_v2.sql
  9,10c9,63
  < CREATE TABLE items (
  <       key VARCHAR(255) UNIQUE PRIMARY KEY,
  ---
  > CREATE TABLE sqlite_sequence(name,seq);
  > CREATE TABLE tags (
  >       id INTEGER PRIMARY KEY,
  >       name VARCHAR(255) UNIQUE);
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
  > CREATE TABLE IF NOT EXISTS "comments" (
  >       id INTEGER PRIMARY KEY AUTOINCREMENT,
  >       item_id INTEGER,
  >       post_time FLOAT,
  >       anonymous BOOLEAN,
  >       anon_id VARCHAR(255),
  >       anon_name VARCHAR(255),
  >       account_id INTEGER DEFAULT NULL,
  >       text BLOB,
  >       FOREIGN KEY(item_id) REFERENCES items(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE,
  >       FOREIGN KEY(account_id) REFERENCES accounts(id));
  > CREATE INDEX comments_item_id ON comments(item_id) ;
  > CREATE TABLE IF NOT EXISTS "shares" (
  >       id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
  >       uuid BLOB UNIQUE,
  >       enabled BOOLEAN DEFAULT true,
  >       anon_comments_enabled BOOLEAN DEFAULT true,
  >       anon_comments_locked BOOLEAN DEFAULT false,
  >       album_id INT,
  >       FOREIGN KEY(album_id) REFERENCES albums(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE);
  > CREATE TABLE IF NOT EXISTS "albums" (
  >       id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
  >       uuid BLOB UNIQUE NOT NULL,
  >       owner_id INTEGER,
  >       is_local BOOLEAN DEFAULT NULL,
  >       device_id BLOB DEFAULT NULL,
  11a65
  >       description TEXT,
  13c67,80
  <       path_in_library VARCHAR(255),
  ---
  >       path_in_library VARCHAR(255) UNIQUE,
  >       UNIQUE(is_local, owner_id, name) ON CONFLICT REPLACE,
  >       UNIQUE(owner_id, device_id) ON CONFLICT REPLACE,
  >       FOREIGN KEY(owner_id) REFERENCES accounts(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE);
  > CREATE TABLE IF NOT EXISTS "items" (
  >       id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
  >       uuid BLOB UNIQUE NOT NULL,
  >       owner_id INTEGER,
  >       primary_album INTEGER,
  >       name VARCHAR(255),
  >       source_path VARCHAR(255),
  >       path_in_library VARCHAR(255) UNIQUE,
  16a84,85
  >       initial_file_hash VARCHAR(255),
  >       initial_file_size INT,
  18,25c87,103
  < CREATE TABLE albums (
  <       id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
  <       name VARCHAR(255),
  <       description TEXT,
  <       source_path VARCHAR(255),
  <       path_in_library VARCHAR(255));
  < CREATE TABLE sqlite_sequence(name,seq);
  < CREATE TABLE images_of_album (
  ---
  > CREATE TABLE accounts (
  >       id INTEGER PRIMARY KEY,
  >       uuid BLOB UNIQUE NOT NULL,
  >       active BOOLEAN DEFAULT true,
  >       username VARCHAR(255) UNIQUE,
  >       is_local BOOLEAN DEFAULT false,
  >       password BLOB,
  >       email VARCHAR(255) DEFAULT NULL UNIQUE,
  >       email_verified FLOAT DEFAULT NULL,
  >       date_created FLOAT,
  >       quota_mb INTEGER DEFAULT 4096 );
  > CREATE INDEX albums_owner_id_index
  >             ON albums(owner_id) ;
  > CREATE INDEX items_key_index ON items(uuid) ;
  > CREATE INDEX albums_uuid_index
  >             ON albums(uuid) ;
  > CREATE TABLE IF NOT EXISTS "items_of_album" (
  27c105
  <       image_key VARCHAR(255),
  ---
  >       item_id INTEGER,
  29,44c107,115
  <       FOREIGN KEY(image_key) REFERENCES items(key));
  < CREATE TABLE shares (
  <       key VARCHAR(255) NOT NULL PRIMARY KEY,
  <       enabled BOOLEAN DEFAULT true,
  <       anon_comments_enabled BOOLEAN DEFAULT true,
  <       anon_comments_locked BOOLEAN DEFAULT false,
  <       album_id INT);
  < CREATE TABLE comments (
  <       id INTEGER PRIMARY KEY AUTOINCREMENT,
  <       item_key VARCHAR(255),
  <       post_time FLOAT,
  <       anonymous BOOLEAN,
  <       anon_id VARCHAR(255),
  <       anon_name VARCHAR(255),
  <       text BLOB,
  <       FOREIGN KEY(item_key) REFERENCES items(key));
  ---
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE,
  >       FOREIGN KEY(item_id) REFERENCES items(id)
  >         ON UPDATE CASCADE
  >         ON DELETE CASCADE);
  > CREATE INDEX items_of_album_album_id_index
  >                ON items_of_album(album_id) ;
  > CREATE INDEX items_of_album_item_id_index
  >                ON items_of_album(item_id) ;
  [1]
