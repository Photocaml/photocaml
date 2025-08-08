  $ mkdir data

  $ photocaml db create-account 2>&1 <<'EOF'| \
  > sed -r 's/^.*[0-9]{3} +//'
  > ulysse
  > ab
  > EOF
  Enter username (min 3 characters)
  Enter password (min 16 characters)
  Error: Invalid password.

  $ photocaml db create-account 2>&1 <<'EOF'| \
  > sed -r 's/^.*[0-9]{3} +//'
  > ulysse
  > abracadabralavista
  > EOF
  Enter username (min 3 characters)
  Enter password (min 16 characters)
  User "ulysse" succesfully created


  $ photocaml db create-account 2>&1 <<'EOF' | \
  > sed -r 's/^.*[0-9]{3} +//'
  > ulysse
  > abracadabralavista
  > N
  > EOF
  Enter username (min 3 characters)
  Enter password (min 16 characters)
  Error: User already exists. Do you want to change her password ? [y/N]
