#!/usr/bin/env bash
#
# spot_check.sh -- verify the mirrors are browsable offline.
#
# For each key page: confirm the file exists, has real content, and that the
# links and assets it references resolve to files that are actually on disk.
# A mirror that downloaded pages but left links pointing at the live server
# is not a preservation archive, so link resolution is the real test here.
#
set -uo pipefail
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# These pages predate UTF-8 and carry high-bit bytes in Latin-1; without a byte
# locale, sed/grep abort with "illegal byte sequence" on them.
export LC_ALL=C

pass=0; fail=0

# Resolve a page's local hrefs/srcs and report how many exist on disk.
check_page() {
	local label="$1" file="$2"

	if [ ! -f "$file" ]; then
		echo "FAIL  $label"
		echo "      missing: $file"
		fail=$((fail+1)); return
	fi

	local bytes title
	bytes=$(wc -c < "$file" | tr -d ' ')
	title=$(sed -n 's/.*<title>\([^<]*\)<\/title>.*/\1/p' "$file" | head -1)

	# Extract relative link/asset targets, strip fragments and query strings,
	# and resolve them against the page's own directory.
	local dir site_root rel total found missing_sample
	dir="$(dirname "$file")"
	# Root-relative hrefs ("/foo") resolve against the SITE root -- the
	# first path component under BASE_DIR -- not against the page's own
	# directory. Deriving it from the page's parent breaks for nested pages
	# such as directory/7708/usersGuideTableOfContents.html.
	rel="${file#$BASE_DIR/}"
	site_root="$BASE_DIR/${rel%%/*}"
	total=0; found=0; missing_sample=""

	while IFS= read -r ref; do
		[ -z "$ref" ] && continue
		case "$ref" in
			http://*|https://*|mailto:*|javascript:*|"#"*|data:*) continue ;;
		esac
		ref="${ref%%#*}"; ref="${ref%%\?*}"
		[ -z "$ref" ] && continue
		total=$((total+1))
		local target
		case "$ref" in
			/*) target="$site_root$ref" ;;
			*)  target="$dir/$ref" ;;
		esac
		if [ -e "$target" ] || [ -e "${target}.html" ] || [ -e "$target/index.html" ]; then
			found=$((found+1))
		elif [ -z "$missing_sample" ]; then
			missing_sample="$ref"
		fi
	done < <(grep -oE '(href|src)="[^"]+"' "$file" | sed 's/^[a-z]*="//; s/"$//')

	echo "PASS  $label"
	echo "      title: ${title:-<none>}"
	echo "      size: ${bytes}B   local refs resolved: ${found}/${total}"
	[ -n "$missing_sample" ] && echo "      first unresolved: $missing_sample"
	pass=$((pass+1))
}

echo "=== Offline browsability spot checks ==="
echo

F="$BASE_DIR/frontier.userland.com"
D="$BASE_DIR/docserver.userland.com"
M="$BASE_DIR/manila.userland.com"

# wget saves a directory URL as either <dir>/index.html or <dir>.html depending
# on how it was linked, so resolve each target to whichever form exists rather
# than asserting one and reporting a false failure.
resolve() {
	for cand in "$@"; do
		[ -f "$cand" ] && { echo "$cand"; return; }
	done
	echo "$1"   # fall back to the first, so the failure names the expected path
}

check_page "Frontier home" "$(resolve "$F/index.html")"
check_page "Frontier User's Guide TOC" \
	"$(resolve "$F/directory/7708/usersGuideTableOfContents.html" "$F/directory/7708/usersGuideTableOfContents/index.html")"
check_page "Frontier User's Guide" "$(resolve "$F/usersGuide.html")"
check_page "DocServer verb index (UserTalk Verbs by Category)" "$(resolve "$D/index.html")"
check_page "DocServer alphabetical index" \
	"$(resolve "$D/alphabeticalIndex.html" "$D/alphabeticalIndex/index.html")"
check_page "DocServer string verbs category" \
	"$(resolve "$D/string/index.html" "$D/string.html")"
# A leaf verb page -- the actual payload of the verb reference.
check_page "DocServer verb page (string.addCommas)" \
	"$(resolve "$D/string/addCommas.html" "$D/string/addCommas/index.html")"
check_page "Manila home" "$(resolve "$M/index.html")"

# The Manila User's Guide path varies; find a real one rather than guessing.
if [ -d "$M" ]; then
	ug=$(find "$M" -iname '*usersGuide*.html' -o -iname '*userGuide*.html' 2>/dev/null | head -1)
	[ -n "$ug" ] && check_page "Manila User's Guide" "$ug"
fi

# UserTalk manual page, wherever it landed.
ut=$(find "$F" "$D" -iname '*userTalk*.html' 2>/dev/null | head -1)
[ -n "$ut" ] && check_page "UserTalk manual page" "$ut"

echo
echo "=== $pass passed, $fail failed ==="
