#!/bin/bash
# Create one Grafana login per trainee (role Editor, so they can build their own panels).
# Run it anywhere that can reach Grafana, for example AWS CloudShell:
#   bash grafana-users.sh http://<grafana-ip>:3000 user1 user2 user3
# It asks for the Grafana admin password (the one you set at first sign-in),
# or reads it from GRAFANA_ADMIN_PASSWORD. Each new password is printed once: hand it out.
set -euo pipefail
URL="${1:?Usage: bash grafana-users.sh http://<grafana-ip>:3000 name1 name2 ...}"
shift
[ $# -gt 0 ] || { echo "Give at least one trainee name"; exit 1; }
URL="${URL%/}"
if [ -z "${GRAFANA_ADMIN_PASSWORD:-}" ]; then
  read -r -s -p "Grafana admin password: " GRAFANA_ADMIN_PASSWORD; echo
fi
AUTH="admin:$GRAFANA_ADMIN_PASSWORD"
code=$(curl -s -o /dev/null -w '%{http_code}' -u "$AUTH" "$URL/api/org")
[ "$code" = 200 ] || { echo "Grafana at $URL refused the admin login (HTTP $code). Check the address and password."; exit 1; }

printf '%-16s %s\n' "LOGIN" "PASSWORD"
for name in "$@"; do
  if curl -fs -u "$AUTH" "$URL/api/users/lookup?loginOrEmail=$name" >/dev/null; then
    printf '%-16s %s\n' "$name" "(already exists, not changed)"
    continue
  fi
  pw=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 12 || true)
  body=$(printf '{"name":"%s","login":"%s","email":"%s@lab.local","password":"%s","OrgId":1}' "$name" "$name" "$name" "$pw")
  if out=$(curl -fs -u "$AUTH" -H 'Content-Type: application/json' -X POST "$URL/api/admin/users" -d "$body"); then
    id=$(printf '%s' "$out" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')
    # Editor in the main organisation (new users start as Viewer unless the server says otherwise)
    curl -fs -u "$AUTH" -H 'Content-Type: application/json' -X PATCH "$URL/api/org/users/$id" -d '{"role":"Editor"}' >/dev/null || true
    printf '%-16s %s\n' "$name" "$pw"
  else
    printf '%-16s %s\n' "$name" "(could not create)"
  fi
done
