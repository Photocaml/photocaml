let alter_table ~table_name ?(new_name = table_name) ~temp_table_name
    ~temp_table ~copy () =
  [
    Migration.Query temp_table;
    copy;
    Query (Format.sprintf "DROP TABLE %s" table_name);
    Query
      (Format.sprintf "ALTER TABLE %s RENAME TO %s" temp_table_name new_name);
  ]
