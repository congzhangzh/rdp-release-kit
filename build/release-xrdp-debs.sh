#!/bin/bash
# The Debian 13 xrdp packages (x86_64) a kit release's login tests log in to:
#
#   build/release-xrdp-debs.sh <release> <dir>
#
# The release's own; a release whose xrdp build failed has none (xrdp is
# optional: Boss Cong, "xrdp is optional, shadow server and sesman first"),
# so then those of the release its install.json names ("xrdp_release",
# build/xrdp-install-notes.sh --absent), else of the newest xrdp-* pre-release.
# Expects GH_TOKEN and GITHUB_REPOSITORY.
set -euo pipefail

RELEASE=$1 DIR=$2
REPO=${GITHUB_REPOSITORY:?}
PATTERN='*debian-13_amd64.deb'
mkdir -p "$DIR"

get() { gh release download "$1" -R "$REPO" -D "$DIR" -p "$PATTERN" 2> /dev/null; }

if get "$RELEASE"; then
    echo "xrdp packages of $RELEASE"
    exit 0
fi
echo "::warning::release $RELEASE has no xrdp packages (its xrdp build failed): the login tests take older ones"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
from=
if gh release download "$RELEASE" -R "$REPO" -D "$tmp" -p install.json 2> /dev/null; then
    from=$(jq -r '.xrdp_release // empty' "$tmp/install.json")
fi
if [ -n "$from" ] && get "$from"; then
    echo "xrdp packages of $from (named by $RELEASE's install.json)"
    exit 0
fi
newest=$(gh release list -R "$REPO" -L 1000 --json tagName,isPrerelease,isDraft,publishedAt \
    -q '[.[] | select(.isPrerelease and (.isDraft | not) and (.tagName | startswith("xrdp-")))] | sort_by(.publishedAt) | last | .tagName')
# an empty tag would make gh take the Latest release, not fail
[ -n "$newest" ] || { echo "release-xrdp-debs.sh: no xrdp packages for $RELEASE, and no xrdp-* pre-release" >&2; exit 1; }
get "$newest" || { echo "release-xrdp-debs.sh: $newest has no $PATTERN" >&2; exit 1; }
echo "xrdp packages of $newest (the newest xrdp pre-release)"
