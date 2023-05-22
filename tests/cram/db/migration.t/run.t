
Migrate v1 --> v2
  $ cp data/db.sqlite.v1 data/db.sqlite
  $ chmod a+w data/db.sqlite

  $ photocaml scan --log-level=info library 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder library/, library folder is ./library/
         database  INFO Expected/Current schema version 2/1
         database  INFO Migrating to schema version 2
  aml.model.album  INFO Album already library/album1/ in Db
  aml.model.album  INFO Album already library/ in Db
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisionning database


  $ photocaml scan --log-level=info library 2>&1 |
  > cut -f 3- -d \ | grep schema 
         database  INFO Expected/Current schema version 2/2

  $ ls data/db.sqlite.bak
  data/db.sqlite.bak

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

  $ sqlite3 data/db.sqlite <<EOF
  > .schema
  > EOF
  CREATE TABLE migration
                (id INT NOT NULL PRIMARY KEY CHECK(id = 0),
                 schema_version INT );
  CREATE TABLE dream_session (
        id TEXT PRIMARY KEY,
        label TEXT NOT NULL,
        expires_at REAL NOT NULL,
        payload TEXT NOT NULL);
  CREATE TABLE albums (
        id INTEGER UNIQUE PRIMARY KEY AUTOINCREMENT,
        name VARCHAR(255),
        description TEXT,
        source_path VARCHAR(255),
        path_in_library VARCHAR(255));
  CREATE TABLE sqlite_sequence(name,seq);
  CREATE TABLE comments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_key VARCHAR(255),
        post_time FLOAT,
        anonymous BOOLEAN,
        anon_id VARCHAR(255),
        anon_name VARCHAR(255),
        text BLOB,
        FOREIGN KEY(item_key) REFERENCES items(key));
  CREATE TABLE IF NOT EXISTS "items" (
        id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
        key VARCHAR(255) UNIQUE,
        name VARCHAR(255),
        source_path VARCHAR(255),
        path_in_library VARCHAR(255),
        st_size INT,
        st_mtime FLOAT,
        st_ctime FLOAT,
        metadata BLOB);
  CREATE TABLE IF NOT EXISTS "items_of_album" (
        album_id INTEGER,
        item_key VARCHAR(255),
        FOREIGN KEY(album_id) REFERENCES albums(id)
          ON UPDATE CASCADE
          ON DELETE CASCADE,
        FOREIGN KEY(item_key) REFERENCES items(key)
          ON UPDATE CASCADE
          ON DELETE CASCADE);
  CREATE INDEX items_of_album_album_id_index
          ON items_of_album(album_id) ;
  CREATE INDEX items_of_album_item_key_index
          ON items_of_album(item_key) ;
  CREATE TABLE IF NOT EXISTS "shares" (
        id INTEGER PRIMARY KEY, -- Maps to sqlite's [rowid]
        key VARCHAR(255) UNIQUE,
        enabled BOOLEAN DEFAULT true,
        anon_comments_enabled BOOLEAN DEFAULT true,
        anon_comments_locked BOOLEAN DEFAULT false,
        album_id INT);
  CREATE INDEX comments_item_key_index ON comments(item_key) ;
  CREATE TABLE tags (
        id INTEGER PRIMARY KEY,
        name VARCHAR(255) UNIQUE);
  CREATE TABLE tags_of_items (
        item_id INTEGER,
        tag_id INTEGER,
        score FLOAT,
        box_xmin FLOAT,
        box_ymin FLOAT,
        box_xmax FLOAT,
        box_ymax FLOAT,
        UNIQUE
          (item_id,tag_id,score,box_xmin,box_ymin,box_xmax,box_ymax)
          ON CONFLICT IGNORE,
        FOREIGN KEY(item_id) REFERENCES items(id)
          ON UPDATE CASCADE
          ON DELETE CASCADE,
        FOREIGN KEY(tag_id) REFERENCES tags(id)
          ON UPDATE CASCADE
          ON DELETE CASCADE);
  CREATE INDEX tags_of_items_item_id_index
          ON tags_of_items(item_id) ;
  CREATE INDEX items_of_album_tag_id_index
          ON tags_of_items(tag_id) ;
