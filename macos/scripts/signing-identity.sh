#!/usr/bin/env bash
# Prints the identity to sign a build with.
#
#   scripts/signing-identity.sh [--test|--distribution]
#
# SIGNING_IDENTITY, when set, is the answer as given. A test build (--test) is signed ad
# hoc ("-"). Neither looks anything up, so neither asks the login Keychain.
# Otherwise: the SHA-1 of the "Apple Development" identity whose certificate has OU=<team>
# (default MJ53Q33F9P; set SIGNING_TEAM to change team), or "-" with a warning when there
# is none.
set -uo pipefail
case "${1:-}" in
    ""|--test) ;;
    --distribution)
        [[ "${SIGNING_IDENTITY:-}" == "Developer ID Application: "?* ]] || {
            echo "Distribution requires the full Developer ID Application identity in SIGNING_IDENTITY." >&2
            exit 1
        }
        printf '%s\n' "$SIGNING_IDENTITY"
        exit 0 ;;
    *) echo "usage: signing-identity.sh [--test|--distribution]" >&2; exit 2 ;;
esac
if [[ -n "${SIGNING_IDENTITY:-}" ]]; then printf '%s\n' "$SIGNING_IDENTITY"; exit 0; fi
if [[ "${1:-}" == "--test" ]]; then echo "-"; exit 0; fi
team="${SIGNING_TEAM:-MJ53Q33F9P}"
while read -r hash name; do
    subject="$(security find-certificate -c "$name" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null || true)"
    if [[ "$subject" == *"OU=$team"* || "$subject" == *"OU = $team"* ]]; then
        echo "$hash"
        exit 0
    fi
done < <(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\) "\(Apple Development[^"]*\)".*/\1 \2/p')
echo "warning: no Apple Development identity for team $team; signing ad hoc" >&2
echo "-"
