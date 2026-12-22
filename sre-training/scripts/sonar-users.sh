#!/bin/bash
# Create one SonarQube user per trainee. Run on the class tools server:
#   bash ~/sre-training/scripts/sonar-users.sh user1 user2 user3
# It asks for the SonarQube admin password and prints each new user's password once.
set -euo pipefail
[ $# -gt 0 ] || { echo "Usage: bash $0 user1 user2 ..."; exit 1; }
SONAR="${SONAR:-http://localhost:9000}"
read -rs -p "SonarQube admin password: " ADMINPW; echo
for n in "$@"; do
  P="Lab-$(openssl rand -hex 5)A9"
  # SonarQube 10.4 and later: v2 API; older versions: api/users/create
  if curl -sf -u "admin:$ADMINPW" -H 'Content-Type: application/json' \
       -d "{\"login\":\"$n\",\"name\":\"$n\",\"password\":\"$P\"}" \
       "$SONAR/api/v2/users-management/users" >/dev/null \
     || curl -sf -u "admin:$ADMINPW" -X POST "$SONAR/api/users/create" \
       --data-urlencode "login=$n" --data-urlencode "name=$n" --data-urlencode "password=$P" >/dev/null; then
    echo "$n  $P"
  else
    echo "$n  not created (it exists already, or the admin password is wrong)"
  fi
done
