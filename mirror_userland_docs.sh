#!/usr/bin/env bash
#
# mirror_userland_docs.sh -- polite preservation mirror of the three still-live
# UserLand documentation sites.
#
# These sites run UserLand Frontier 9.5 on Windows NT and have historically
# rate-limited aggressive crawlers. Every knob here is set for politeness:
# one request at a time, a 1-second randomized wait between requests, no
# robots.txt override, and a contactable user agent. Sites are crawled
# SEQUENTIALLY, never in parallel.
#
# Usage:
#   ./mirror_userland_docs.sh              # mirror all three sites
#   ./mirror_userland_docs.sh docserver    # mirror only the named site(s)
#
set -uo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$BASE_DIR/logs"
mkdir -p "$LOG_DIR"

USER_AGENT="userland-docs-archive mirror (preservation; contact me@jakesav.in)"

# Assets (CSS background images, shared graphics) live on static.userland.com.
# Allowing that host as a --span-hosts target keeps pages browsable offline
# without opening the crawl to the wider web.
ASSET_HOST="static.userland.com"

# robots.txt on all three sites disallows only referrer-statistics pages,
# which are not documentation. We honor robots.txt (no -e robots=off) and
# additionally reject those paths explicitly.
#
# The remaining patterns bound an otherwise unbounded crawl. These Manila sites
# expose discussion boards whose message IDs run past 15000, and each message is
# reachable under several ?mode= variants plus per-day calendar navigation that
# generates date URLs indefinitely. Left unchecked the forum crawl runs for weeks,
# never reaches the documentation, and hammers fragile hardware for near-duplicate
# pages. Preserving the docs is the goal, so the forums and the duplicate
# mode/calendar views are excluded:
#   /discuss/          discussion boards (docs are reachable without them --
#                      the User's Guide TOC links from top-level navigation)
#   msgReader          individual forum messages, wherever they appear
#   ?mode= / y=&m=&d=  duplicate renderings and calendar navigation of a page
#                      already captured at its canonical URL
#   /edit/ /signUp     editing and account forms; not content
REJECT_REGEX='.*(/stats/referers|/discuss/|msgReader|[?&]mode=|[?&]d=[0-9]|/edit/|signUp).*'

SITES=("frontier.userland.com" "docserver.userland.com" "manila.userland.com")
if [ "$#" -gt 0 ]; then
	SITES=()
	for arg in "$@"; do
		case "$arg" in
			*.userland.com) SITES+=("$arg") ;;
			*) SITES+=("$arg.userland.com") ;;
		esac
	done
fi

mirror_site() {
	local site="$1"
	local out_dir="$BASE_DIR/$site"
	local log_file="$LOG_DIR/${site%%.*}.log"

	mkdir -p "$out_dir"

	echo "=== $site -> $out_dir (log: $log_file) ==="
	echo "started: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"

	wget \
		--mirror \
		--convert-links \
		--page-requisites \
		--adjust-extension \
		--no-parent \
		--no-host-directories \
		--directory-prefix="$out_dir" \
		--span-hosts \
		--domains="$site,$ASSET_HOST" \
		--reject-regex="$REJECT_REGEX" \
		--wait=1 \
		--random-wait \
		--tries=3 \
		--timeout=30 \
		--waitretry=10 \
		--user-agent="$USER_AGENT" \
		--append-output="$log_file" \
		"http://$site/"

	local rc=$?
	echo "finished: $(date -u '+%Y-%m-%dT%H:%M:%SZ') (wget exit $rc)"
	echo "size: $(du -sh "$out_dir" | cut -f1)  html files: $(find "$out_dir" -name '*.html' | wc -l | tr -d ' ')"
	return $rc
}

for site in "${SITES[@]}"; do
	mirror_site "$site"
	echo
done
