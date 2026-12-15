#!/usr/bin/env bash
# Prints the SHA-1 of the "Apple Development" identity whose certificate has OU=<team>
# (default MJ53Q33F9P), or "-" (ad hoc) when there is none. Set SIGNING_TEAM to change team.
set -uo pipefail
team="${SIGNING_TEAM:-MJ53Q33F9P}"
while read -r hash name; do
    subject="$(security find-certificate -c "$name" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null || true)"
    if [[ "$subject" == *"OU=$team"* || "$subject" == *"OU = $team"* ]]; then
        echo "$hash"
        exit 0
    fi
done < <(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\) "\(Apple Development[^"]*\)".*/\1 \2/p')
echo "-"
