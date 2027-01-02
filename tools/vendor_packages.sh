#!/usr/bin/env bash
# ORIGINAL: the list of upstream's package files this repository holds (S13SLICE4, audit D-1671 item 3) — no swipl-devel counterpart.
# tools/vendor_packages.sh — writes and checks tools/package_blobs.txt: every file under packages/ (packages/plunit has its own
# list, tools/plunit_blobs.txt) that is a byte-identical copy of a file of the pinned upstream tree, as `git ls-tree -r` lists it there.
#
#   tools/vendor_packages.sh manifest < ROWS    print the list for ROWS, one per line: `<upstream path>`, or `<upstream path><TAB><path here>`
#                                               for a file that lies at another path here (dterm.sh then exempts it at that path only);
#                                               a file whose own header names the GPL or the LGPL gets no row: it is an error
#   tools/vendor_packages.sh check              the committed list, line for line, is what upstream's tree gives for its own rows
#                                               (exit 0 equal, 1 it differs, 3 no upstream checkout: nothing was compared)
#   tools/vendor_packages.sh gpl                the files under packages/ whose own header (the comment they begin with) names the GPL or the LGPL
#   tools/vendor_packages.sh sum                the line of D0164_LIST_SHA256 in tools/githooks/dterm.sh for the list as it is (printed, not written)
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
# S13PKGFIXP, upstream's fixes in the package files after 11.1.0, each the whole file at the last package commit taken:
# chr 44cbeb2 fc747eb; clib 5b42736 8d81939; cql 243ffb9; pldoc 035c4e0 20f86f1 1ec712b 0904e05 5f917d5 b20e55e
# d07595e 7cc0682; semweb ad017be; sgml 92ee6a9; xpce 7cc033e7a
# S13PKGJ: clib 1eb5348 (test_socket.pl; socket.pl has no row), http 418f22c, xpce 92f78f8ed,
# libedit 9207684, ssl 3d73eb0 (ssl.pl and tests/*.cnf)
SYNCED=$'2545ff40587177fc7caa83ba2ed7f3258e61eddf\tpackages/pldoc/doc_library.pl
faef9f24966b67d9b0489b157d6ee9f5e7f32635\tpackages/chr/chr_swi.pl
7ab3fbec10e63c485afeeacef8a63645f335c259\tpackages/clib/filesex.pl
b00c1c4369b649e10c0c882777b160bcf9c47e4b\tpackages/clib/test_filesex.pl
06708bc91d4876260d529346516d86e32849a120\tpackages/clib/test_udp_sockets.pl
a42c20dbb123ac04405658784724889ea4c5c102\tpackages/cql/cql_database.pl
75b01a0f99d2549ab4aa7230028f9c0d203c2cd4\tpackages/pldoc/doc_html.pl
dbebfd2b8793a2c1edd01832d1ee08cc50c4c008\tpackages/pldoc/doc_htmlsrc.pl
4b270a600473f251b9426452ced26740cfe6a04d\tpackages/pldoc/doc_http.pl
6880109e1584ee45fc92b8dc549621f38380f36a\tpackages/pldoc/doc_man.pl
7de8110d2b70763c69b90ecc1165f44932123752\tpackages/pldoc/doc_search.pl
06e8485e3d8cbc19b194194c8dc4375904e3c9ab\tpackages/pldoc/pllisting.css
3e67fd20be29037e5920d7c3311a548361a8ab96\tpackages/semweb/rdf_prefixes.pl
df3d783ddfc52f43fc598e42c3443269c3356531\tpackages/semweb/turtle.pl
3f144c071867b24afb342f28a6d7b5ff901e75d0\tpackages/sgml/sgml_write.pl
a6e211bf4859df0c84d06ed934782a6911f7ebe5\tpackages/sgml/test_sgml_write.pl
cac52319c17513a7d042c3aac27f1e74fd0ae0cb\tpackages/xpce/prolog/boot/pce_principal.pl
aa3011bf85a6a8fbc18f89d983dc4866958982ee\tpackages/clib/test_socket.pl
2d01c47b740c147b03fc23c1ac0ca3fe670d90c8\tpackages/http/http_wrapper.pl
7cd4e4e6597e596f02972131ab733d818a46607a\tpackages/xpce/prolog/lib/epilog_safe.pl
d70a428d926fac6aac2ee2ef7bee3b2a324fd061\tpackages/libedit/editline.pl
ded7563cf78bd181473dc6746ce238c7cefd9a32\tpackages/ssl/ssl.pl
5f4b91437e69c6a43d4305de9619c7fa7371d6fe\tpackages/ssl/tests/12.cnf
a11f62e81eb54c2101fa17e262883cfb36a5282d\tpackages/ssl/tests/13.cnf
cc4cdc3753e1c97681f8dbceef12be99181c3d4e\tpackages/ssl/tests/14_tail.cnf
5735a47394202f7b1e75b2e5ded2bf2921badaee\tpackages/ssl/tests/15.cnf
5735a47394202f7b1e75b2e5ded2bf2921badaee\tpackages/ssl/tests/16.cnf
1743f91e5f4bafe7d09ae7924c9f0e82a52f85a9\tpackages/ssl/tests/17.cnf
ce71e32382626243d22139c57b7af4131613ff6c\tpackages/ssl/tests/18_tail.cnf
1751cce358f6b3e164a2ef488d7c2b3bda0614ad\tpackages/ssl/tests/19_tail.cnf
af6122a7914639591c915aa88b2e010443f56870\tpackages/ssl/tests/20_tail.cnf
b0ba211887aff178f7611feccfc47d2efbeb83ce\tpackages/ssl/tests/21_tail.cnf
f2e3653e098392aab91711b690571dff375afa2c\tpackages/ssl/tests/22_tail.cnf
eff617b73eba59a361eaaf4b3f369feb835a4517\tpackages/ssl/tests/23.cnf
eff617b73eba59a361eaaf4b3f369feb835a4517\tpackages/ssl/tests/24.cnf
6ca9db87d752c669901b1ea1f80c280189f0bc14\tpackages/ssl/tests/25_tail.cnf
2d6260bf6d905a3d3ef5345facde7201c2f69ba1\tpackages/ssl/tests/26_tail.cnf
d47596eab2065640aca987209e496cdf6a10dd0d\tpackages/ssl/tests/27_tail.cnf
e99c49b65ce5875fb6f99c564aa086e06ec8786e\tpackages/ssl/tests/server.cnf'
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# gpl_headers FILE… — those of the files whose header names the GPL or the LGPL. The header is the comment the file begins with (%, #, ;,
# //, C's and HTML's), joined to one line, so that a name broken over two lines is found.
gpl_headers() {
    LC_ALL=C awk '
        function done() { if (file != "" && tolower(head) ~ /(^|[^a-z0-9_])l?gpl|general +public +licen[sc]e|gnu\.org\/(licenses|copyleft)/) print file }
        function take(s) { sub(/^[%#*;\/ \t]+/, "", s); head = head " " s }
        FNR == 1 { done(); file = FILENAME; head = ""; upto = ""; body = 0 }
        body { next }
        {
            s = $0
            sub(/\r$/, "", s)
            sub(/^[ \t]+/, "", s)
            if (upto != "") { take(s); if (index(s, upto)) upto = "" }
            else if (s ~ /^\/\*/) { take(s); if (!index(substr(s, 3), "*/")) upto = "*/" }
            else if (s ~ /^<!--/) { take(s); if (!index(s, "-->")) upto = "-->" }
            else if (s == "" || s ~ /^[%#;]/ || s ~ /^\/\//) take(s)
            else body = 1
        }
        END { done() }' "$@"
}

# manifest — ROWS on stdin, the list on stdout; a row whose upstream path is not in the pinned tree is an error
manifest() {
    LC_ALL=C sort -u > "$work/rows"
    [ -s "$work/rows" ] || { echo "vendor_packages: no rows" >&2; return 2; }
    awk -F'\t' '{ print $NF }' "$work/rows" | (cd "$root" && while IFS= read -r p; do [ ! -f "$p" ] || printf '%s\0' "$p"; done) > "$work/here"
    if [ -s "$work/here" ]; then
        (cd "$root" && export -f gpl_headers && xargs -0 bash -c 'gpl_headers "$@"' _ < "$work/here") > "$work/gpl"
        [ ! -s "$work/gpl" ] || { sed 's/^/vendor_packages: its header names the GPL or the LGPL, no row: /' "$work/gpl" >&2; return 2; }
    fi
    : > "$work/tree"
    : > "$work/links"
    local p id
    while read -r p; do
        id="$(git -C "$up" ls-tree "$pin" "packages/$p" | awk '$2 == "commit" { print $3 }')"
        [ -n "$id" ] || { echo "vendor_packages: packages/$p is no submodule of $pin" >&2; return 2; }
        # THE NAMED DIFFERENCE (NOTICE): packages/xpce stands at a later commit than the pin's gitlink, whose fixes it keeps. It ends by
        # itself when the pin's gitlink changes (test/test_vendored_packages.jl _VK_AHEAD then fails).
        [ "$p $id" != "xpce 5d3ebfc0075c15a9e2c99d131ec15b1c169c2ab8" ] || id=9f4ccff04eb5a47fb0b7d97cf5b2b4b5ab0e4d1c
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
gpl) (cd "$root" && export -f gpl_headers && find packages -type f ! -name '*.jl' -print0 | LC_ALL=C sort -z | xargs -0 bash -c 'gpl_headers "$@"' _) ;;
sum) echo "$pin $(sha256sum < "$list" | cut -d' ' -f1)" ;;
*) echo "usage: tools/vendor_packages.sh manifest < ROWS | check | gpl | sum" >&2; exit 2 ;;
esac
