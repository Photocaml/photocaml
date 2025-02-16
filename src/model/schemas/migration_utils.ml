let alter_table ~table_name ?(new_name = table_name) ~temp_table_name
    ~temp_table ~copy () =
  [
    temp_table;
    copy;
    Format.sprintf "DROP TABLE %s" table_name;
    Format.sprintf "ALTER TABLE %s RENAME TO %s" temp_table_name new_name;
  ]
