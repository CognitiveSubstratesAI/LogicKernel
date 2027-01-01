#!/usr/bin/env bash
# ORIGINAL: the list of upstream's package files this repository holds (S13SLICE4, audit D-1671 item 3) — no swipl-devel counterpart.
# tools/vendor_packages.sh — writes and checks tools/package_blobs.txt: every file under packages/ (packages/plunit has its own
# list, tools/plunit_blobs.txt) that is a byte-identical copy of a file of the pinned upstream tree, as `git ls-tree -r` lists it there.
#
#   tools/vendor_packages.sh manifest < ROWS    print the list for ROWS, one per line: `<upstream path>`, or `<upstream path><TAB><path here>`
#                                               for a file that lies at another path here (dterm.sh then exempts it at that path only)
#   tools/vendor_packages.sh check              the committed list, line for line, is what upstream's tree gives for its own rows
#                                               (exit 0 equal, 1 it differs, 3 no upstream checkout: nothing was compared)
#
# The commit is `commit:` of vendor/swipl-devel/PIN, the one the vendored files were copied from (tools/SWIPL_VERSION's in a tree without that
# file, as tools/githooks/dterm.sh reads it), each package's commit the gitlink of that commit. The checkout is
# LOGICKERNEL_UPSTREAM_SWIPL_DEVEL or ~/dev-zone/swipl-devel, with its submodules. The list's readers: test/test_vendored_packages.jl
# (each file here is its blob, and the list is upstream's tree) and tools/githooks/dterm.sh, which pins the list's SHA-256
# (D0164_LIST_SHA256): after a change of the list, that pin changes too.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
list="$root/tools/package_blobs.txt"
up="${LOGICKERNEL_UPSTREAM_SWIPL_DEVEL:-$HOME/dev-zone/swipl-devel}"
pinfile="$root/vendor/swipl-devel/PIN"
[ -e "$pinfile" ] || pinfile="$root/tools/SWIPL_VERSION"
pin="$(sed -n 's/^commit: \([0-9a-f]*\)$/\1/p' "$pinfile")"
[ "${#pin}" = 40 ] || { echo "vendor_packages: no commit in ${pinfile#"$root/"}" >&2; exit 2; }
# files with a later repair of upstream, `blob id<TAB>path` (test/test_vendored_packages.jl has the same rows, _VK_SYNCED):
# doc_library.pl: swipl-devel 730dceb9e = packages-pldoc 3abaaf9c6 (V11.1.3)
SYNCED=$'2545ff40587177fc7caa83ba2ed7f3258e61eddf\tpackages/pldoc/doc_library.pl'
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# manifest — ROWS on stdin, the list on stdout; a row whose upstream path is not in the pinned tree is an error
manifest() {
    LC_ALL=C sort -u > "$work/rows"
    [ -s "$work/rows" ] || { echo "vendor_packages: no rows" >&2; return 2; }
    : > "$work/tree"
    : > "$work/links"
    local p id
    while read -r p; do
        id="$(git -C "$up" ls-tree "$pin" "packages/$p" | awk '$2 == "commit" { print $3 }')"
        [ -n "$id" ] || { echo "vendor_packages: packages/$p is no submodule of $pin" >&2; return 2; }
        echo "# SUBMODULE packages/$p $id" >> "$work/links"
        git -C "$up/packages/$p" ls-tree -r "$id" | sed "s|	|	packages/$p/|" >> "$work/tree"
    done < <(cut -d/ -f2 "$work/rows" | LC_ALL=C sort -u)
    echo "# SWI-Prolog/swipl-devel $pin — the upstream files of packages/ this repository holds, byte for byte, as \`git ls-tree -r\` lists"
    echo "# them in the package commits below (the submodules of that commit): mode, type, blob id, upstream's path, which is the path here too. A line"
    echo "# with a second path is a file that lies at that path here. Written by tools/vendor_packages.sh; read by test/test_vendored_packages.jl"
    echo "# and by tools/githooks/dterm.sh, which pins this file's SHA-256."
    cat "$work/links"
    printf '%s\n' "$SYNCED" > "$work/synced"
    awk -F'\t' 'FILENAME == ARGV[1] { fix[$2] = $1; next }
        FILENAME == ARGV[2] { at[$2] = $1; if ($2 in fix) sub(/[0-9a-f]+$/, fix[$2], at[$2]); next }
        !($1 in at) { print "vendor_packages: not in the pinned tree: " $1 > "/dev/stderr"; bad = 1; next }
        { print at[$1] "\t" $0 }
        END { exit bad }' "$work/synced" "$work/tree" "$work/rows"
}

case "${1:-}" in
manifest) manifest ;;
check)
    [ -d "$up/.git" ] || [ -f "$up/.git" ] || { echo "vendor_packages: no upstream checkout at \$LOGICKERNEL_UPSTREAM_SWIPL_DEVEL or ~/dev-zone/swipl-devel: nothing was compared"; exit 3; }
    grep -v '^#' "$list" | cut -f2- | manifest > "$work/want"
    if cmp -s "$work/want" "$list"; then
        echo "vendor_packages: $(grep -vc '^#' "$list") lines, each one upstream's at $pin, $(printf '%s\n' "$SYNCED" | wc -l) of them with a later repair of upstream"
    else
        echo "vendor_packages: tools/package_blobs.txt is not upstream's tree at $pin:"
        diff "$work/want" "$list" | cut -c1-200 | awk 'NR <= 20'
        exit 1
    fi
    ;;
*) echo "usage: tools/vendor_packages.sh manifest < ROWS | check" >&2; exit 2 ;;
esac
