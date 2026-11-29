#!/bin/bash
# B5a, for the owner's Mac: is this Mac ready to give the kit its signing secrets? Read-only:
# lists the code-signing identities of the login keychain by kind and team (never a holder's
# name), says whether a "Developer ID Application" one is there, and whether an App Store
# Connect API key file (AuthKey_<id>.p8) is in ~, ~/Downloads or ~/.appstoreconnect/private_keys,
# by name only (the key's content is never read). Then the lines still to run.
#
#   bash build/macos/signing-ready.sh
set -uo pipefail
export LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
[ "$(uname -s)" = Darwin ] || { echo "macOS only"; exit 1; }

echo "Code-signing identities in your keychains (kind, team):"
ids=$(security find-identity -v -p codesigning | awk '/^ *[0-9]+\)/')
devid_teams=
if [ -z "$ids" ]; then
    echo "  none"
else
    while IFS= read -r l; do
        name=$(printf '%s\n' "$l" | awk -F'"' '{ print $2 }')
        kind=${name%%:*}
        team=$(printf '%s\n' "$name" | sed -n 's/.*(\([A-Z0-9]\{10\}\))$/\1/p')
        echo "  - $kind, team ${team:-?}"
        [ "$kind" != "Developer ID Application" ] || devid_teams="$devid_teams $team"
    done <<< "$ids"
fi
echo
if [ -n "$devid_teams" ]; then
    echo "OK  a Developer ID Application identity is here (team$devid_teams): export it (step 2)"
else
    echo "MISSING  no Developer ID Application identity: Xcode > Settings > Accounts > your team >"
    echo "         Manage Certificates > + > Developer ID Application (only the Account Holder can)"
fi
keys=$(ls ~/AuthKey_*.p8 ~/Downloads/AuthKey_*.p8 ~/.appstoreconnect/private_keys/AuthKey_*.p8 2> /dev/null)
if [ -n "$keys" ]; then
    echo "OK  API key file(s), by name only: $(printf '%s\n' "$keys" | xargs -n1 basename | tr '\n' ' ')"
    echo "    keep it: the kit's next round says whether Apple takes it (a new key only if it is lost)"
else
    echo "MISSING  no AuthKey_<id>.p8: App Store Connect > Users and Access > Integrations >"
    echo "         Team Keys > + (role Developer), download it (only once)"
fi
cat << 'EOF'

Then (replace the file names; a line without base64 asks you to paste its value: never leave
one empty, an empty answer stores an empty secret):
  base64 -i DeveloperID.p12 | gh secret set MACOS_CERT_P12_BASE64 --env macos-signing -R congzhangzh/rdp-release-kit
  gh secret set MACOS_CERT_PASSWORD --env macos-signing -R congzhangzh/rdp-release-kit        # types the .p12's password
  gh secret set APPLE_TEAM_ID --env macos-signing -R congzhangzh/rdp-release-kit              # the 10-character team id
  base64 -i AuthKey_XXXXXXXXXX.p8 | gh secret set APPLE_API_KEY_P8_BASE64 --env macos-signing -R congzhangzh/rdp-release-kit
  gh secret set APPLE_API_KEY_ID --env macos-signing -R congzhangzh/rdp-release-kit           # the XXXXXXXXXX of the file name
  gh secret set APPLE_API_ISSUER_ID --env macos-signing -R congzhangzh/rdp-release-kit        # the Issuer ID above the key list
Then tell the release manager "secrets set": once a main round's mac-sign summary says
"ready: yes", it turns MACOS_SIGNING on together with the host's id move (one re-grant).
EOF
