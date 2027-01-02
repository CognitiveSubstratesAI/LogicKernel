#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — the rows of the D-0164 term grep's EXACT-TOKEN ALLOWLIST (audit D-0650
# item 2): tools/githooks/dterm.sh holds the ONE definition (TERMS164, D0164_ALLOW, d0164_filter) that the pre-push
# hook's ci/ arm and tools/prepush.sh step 6 both run as   ... | d0164_filter | grep -iE "$TERMS164".
#
#   tools/test_dterm.sh        exit 0 only if every row passes; nothing is pushed, no repository is touched.
#
# THE ROWS. (1) the reviewed list is pinned (spec = D-0650 item 1) and every entry still contains a strong term
# (an entry that needs no allowlisting is dead weight); (2) each allowlisted token passes alone and in context —
# and each such row first checks that the UNFILTERED text DOES match (a pass row that could not fail proves
# nothing); (3) each strong term outside the list refuses; (4) a strong term next to an allowlisted token on the
# same line refuses; (5) the strong match is case-insensitive, the allowlist is exact; (6) whole token, not
# substring: an identifier character glued to either end keeps the text; (7) the two call sites carry the SAME
# pipeline (filter first, then the match) and define no term list of their own.
# (6b) the `ABOed` token is ADDED beside the phrase 'ABOed run' (audit D-0656 item 1); the guard in dterm.sh keeps the three
# glued-after rows of the phrase refusing.
# (8) FAIL CLOSED (audit D-0652 item 1): with `sed` missing from PATH, or a `sed` that emits nothing, exits 1, is the identity
# or fails on the real stream, the pipeline  ... | d0164_filter | grep -iE "$TERMS164"  prints the sentinel line, so the caller
# refuses; a working `sed` in a restricted PATH still passes the normal rows.
# D-0652 item 1 (Q4): TERMS164 is D-0164's six terms plus five more words (rows "P4-*", assembled from pieces like every
# term here; they were the rows "gap-*" that passed before).
#
# (9) UPSTREAM'S OWN FILES (audit D-1671 item 3; rows "UP-*"): a file is exempt only when its path and its git blob id are one
# entry of tools/package_blobs.txt, and only while that list is the reviewed one and the pin's. A file that lies at another path
# here than upstream's is exempt by its own row, at that path only (audit D-1674 item 1; rows "UP-m*", "UP-n*").
#
# The second list, tools/swipl_test_blobs.txt (audit D-1697 item 1), is read by the same reader; rows "UT-*".
# (10) THE LINES OF THE OWNER'S WORD OF 2026-12-25 (rows "LINE-*"): each passes whole, in the file of its path, and nowhere else;
# "BLOB-*": the library file that passes by path and blob id; "UP-p*": the pin's file and the reviewed lists.
#
# SEAM: LOGICKERNEL_DTERM_TOOLS=<a copy of tools/> (githooks/dterm.sh, githooks/pre-push, prepush.sh are read from
# it): the mutation proof runs this very file against hand-broken copies (evidence/HOOKTERM1/mutation_proof.sh).
# The strong terms below are assembled from pieces so that this file does not match the grep it tests.
set -uo pipefail
TOOLS="${LOGICKERNEL_DTERM_TOOLS:-$(cd "$(dirname "$0")" && pwd)}"
[ -f "$TOOLS/githooks/dterm.sh" ] || { echo "test_dterm: no $TOOLS/githooks/dterm.sh: nothing was tested"; exit 3; }
# shellcheck source=/dev/null
. "$TOOLS/githooks/dterm.sh"
SEG='seg''ment'; SIGS='SIG''SEGV'; CRA='cra''sh'; ABO='abo''rt'; INV='invalid term''_t'; DIE='dies ''of'
pass=0 fail=0

ok() { pass=$((pass + 1)); echo "  ok   $1"; }
bad() { fail=$((fail + 1)); echo "  FAIL $1"; shift; printf '       %s\n' "$@"; }
# hits TEXT — the lines of TEXT that still match after the filter (what the grep of the hook would print)
hits() { printf '%s\n' "$1" | d0164_filter | grep -iE "$TERMS164"; }
raw() { printf '%s\n' "$1" | grep -iE "$TERMS164"; }
# allowed LABEL TEXT — the text matches the strong terms UNFILTERED and not after the filter
allowed() {
    if ! raw "$2" > /dev/null; then bad "$1: the row is vacuous, the raw text holds no strong term" "text: $2"
    elif h="$(hits "$2")"; then bad "$1" "still a hit: $h" "text: $2"
    else ok "$1"; fi
}
# refused LABEL TEXT — the text still matches after the filter
refused() {
    if hits "$2" > /dev/null; then ok "$1"; else bad "$1: NOT refused" "text: $2"; fi
}
# clean LABEL TEXT — no match at all, raw or filtered
clean() {
    if raw "$2" > /dev/null || hits "$2" > /dev/null; then bad "$1: matched" "text: $2"; else ok "$1"; fi
}

# --- 1. the reviewed list ------------------------------------------------------------------------------------
SPEC=(
    'sigCra''shHandler'
    'SIGH_CRA''SH'
    'SIG_PLABO''RT'
    'SIGH_ABO''RT'
    'abo''rt_handler'
    'prolog:abo''rt'
    'unwind(abo''rt)'
    'abo''rt/0'
    'bodies ''of'
    'abo''rted run'
    'abo''rted'
    '"abo''rt"'
    'separate seg''ments in the path'
    'PL_abo''rt_hook'
    'PL_abo''rt_unhook'
    'cleanAbo''rtHooks'
    'PL_abo''rt_process'
    'close_on_abo''rt'
    'abo''rt_sig'
    '_abo''rt_head'
    'EXCEPT_ABO''RT'
    'printCra''shContext'
    'GCREQUEST_ABO''RT'
    'a                 abo''rt to toplevel     | A              alternatives'
    'PL_TRACE_ACTION_ABO''RT'
    'abo''rtProlog'
    '"abo''rt\n"'
    '"abo''rt\\n"'
    '"WARNING: s(stack) and e(xit).  Notably a(abo''rt) often works, but\n"'
    '"Recursive cra''sh; omitting cra''sh report\n"'
    '"\n\nPROLOG STACK (with arguments; may cra''sh if data is corrupted):\n"'
    '"abo''rt to toplevel"'
    '"a:           abo''rt         b:           break\n"'
    'PL_ACTION_ABO''RT'
    '"invalid term''_t %zd (out of range)"'
    '"invalid term''_t %zd (freed)"'
    '"invalid term''_t %zd (not in any foreign frame)"'
    '"invalid term''_t $t (out of range)"'
    '"invalid term''_t $t (freed)"'
    '"invalid term''_t $t (not in any foreign frame)"'
    'sig == 11 && return true                            # SIG''SEGV'
    '`SIGFPE`, `SIG''SEGV`, `SIGBUS`, `SIGILL`, `SIGSYS`'
    'SIGBUS != SIG''SEGV'
    '_halt_exit!(gd, 128 + 6)                            # abo''rt()'
    '_halt_exit!(gd, 128 + 6)                        # abo''rt()'
    'printCra''shContext_running'
    '"Recursive cra''sh; omitting cra''sh report\\n\"'
    '-toplevel goal   (Prolog) abo''rt toplevel goal'
    '"cra''sh"'
    'CH_EX_SEG''MENT'
    'ESC_SEG''MENT'
    'remove_last_seg''ment'
    'removed_dot_seg''ments'
    'mk_sym(T, :seg''ment)'
    '6.2.2.3. Path Seg''ment Normalization'
    '`seg''ment`.  Besides  alphanumerical'
    '$ seg''ment :'
    "enc(seg""ment, 'a/b@c:d', B)"
    'size of data-seg''ment (bytes)'
    'throw/1  to  abo''rt some'
    ':econnabo''rted'
    'abo''rt_transaction'
    'Java_org_jpl7_fli_Prolog_action_1abo''rt'
    '"action_abo''rt"'
    '_sym_is(w, :seg''ment)'
    '"WARNING: mapped exception to abo''rt due to stack overflow\n"'
    '"Cannot wrap abo''rt exception\n"'
    'PLEV_ABO''RT'
    'test_seg''ment_messages'
    'seg''ment_to_template/2'
)
SPEC_N=70
if [ "${#D0164_ALLOW[@]}" = "${#SPEC[@]}" ] && [ "${#SPEC[@]}" = "$SPEC_N" ] && [ "${D0164_ALLOW[*]}" = "${SPEC[*]}" ]; then
    ok "the allowlist is the reviewed list of D-0650 item 1 and its later rulings ($SPEC_N tokens, in order)"
else bad "the allowlist differs from the reviewed list" "has ${#D0164_ALLOW[@]}: ${D0164_ALLOW[*]}"; fi
for t in "${D0164_ALLOW[@]}"; do
    raw "$t" > /dev/null && ok "entry '$t' contains a strong term (it needs the allowlist)" || bad "entry '$t' contains no strong term: dead weight"
done

# --- 2. each allowlisted token passes alone and in context ---------------------------------------------------
for t in "${D0164_ALLOW[@]}"; do
    allowed "pass alone: $t" "$t"
    allowed "pass in a sentence: $t" "see $t here"
    allowed "pass at line start: $t" "$t is named upstream"
    allowed "pass at line end: $t" "named upstream: $t"
    allowed "pass parenthesised: $t" "($t)"
    allowed "pass quoted: $t" "\"$t\""
    allowed "pass after a colon, before a comma: $t" "mk_sym(T, :$t), x"
    allowed "pass after a dot, before a paren: $t" "LK.$t(x)"
    allowed "pass between hyphens: $t" "a-$t-b"
    allowed "pass twice on a line: $t" "$t $t"
    allowed "pass in a markdown table cell: $t" "| \`$t\` | since X |"
done
for i in $(seq 0 $((${#D0164_ALLOW[@]} - 2))); do
    allowed "pass, two different tokens one space apart: ${D0164_ALLOW[$i]} / ${D0164_ALLOW[$((i + 1))]}" "${D0164_ALLOW[$i]} ${D0164_ALLOW[$((i + 1))]}"
done
allowed "pass, all tokens on one line" "${D0164_ALLOW[*]}"
allowed "the goal abort/0 as a whole token, end of a clause" "call ${ABO}/0."
allowed "the phrase in prose" "the ${D0164_ALLOW[8]} the clauses"
allowed "the phrase of an interrupted run" "(can only fail on an ${D0164_ALLOW[9]}, has no twin)"

# --- 3. each strong term outside the list refuses ------------------------------------------------------------
refused "strong: $SEG" "the $SEG of the stack"
refused "strong: $SIGS" "got $SIGS in the walk"
refused "strong: $CRA (bare)" "this $CRA"
refused "strong: ${CRA}es swipl" "${CRA}es swipl"
refused "strong: ${CRA}ed upstream" "${CRA}ed upstream"
refused "strong: ${CRA}es the pin" "${CRA}es the pin"
refused "strong: $ABO (bare)" "the $ABO of the run"
refused "strong: ${ABO}/1" "${ABO}/1"
refused "strong: ${ABO}_handlers (a longer name)" "${ABO}_handlers"
allowed "the upstream IDG field (P1): ${ABO}ed alone is an allowlisted whole token" "it ${ABO}ed"
refused "strong: ${ABO}edly (a longer word)" "it ${ABO}edly"
allowed "the quoted data literal (P2): \"${ABO}\" with its double quotes" "x = \"${ABO}\"."
refused "strong: the bare word next to a quoted one" "\"${ABO}\" and the ${ABO}"
refused "strong: $INV" "an $INV was seen"
refused "strong: $DIE" "the process $DIE a bad pointer"
refused "strong: a name that holds a term: my_${CRA}_site" "my_${CRA}_site(x)"
# D-0652 (P4): the five words D-0164 did not name, now in TERMS164 (they were the rows "gap-*" that passed)
refused "P4-1: a seg""fault word" "a seg""fault in the walk"
refused "P4-2: use-after""-free" "a use-after""-free in the walk"
refused "P4-3: heap-buf""fer" "heap-buf""fer overflow"
refused "P4-4: double ""free" "a double ""free"
refused "P4-5: memory cor""ruption" "memory cor""ruption"
clean "a clean line passes" "f(x) = x + 1 # an ordinary line"
clean "the empty line passes" ""

# --- 4. a strong term NEXT TO an allowlisted token refuses ---------------------------------------------------
for t in "${D0164_ALLOW[@]}"; do
    refused "term before: $SEG $t" "$SEG $t"
    refused "term after: $t $CRA" "$t $CRA"
    refused "term after a comma: $t, $SIGS" "$t, $SIGS"
    refused "term joined by a hyphen: $CRA-$t" "$CRA-$t"
    refused "term on both sides: $INV $t $DIE" "$INV $t $DIE"
    refused "term in the same word list: $t and the $ABO" "$t and the $ABO"
done

# --- 5. case: the strong match is -i, the allowlist is exact -------------------------------------------------
refused "case: upper $SEG" "${SEG^^}"
refused "case: Capital $CRA" "${CRA^}"
refused "case: lower $SIGS" "${SIGS,,}"
refused "case: upper $ABO" "${ABO^^}"
refused "case: mixed $DIE" "Dies ""Of"
refused "case: upper $INV" "${INV^^}"
refused "case: upper ${ABO}/0 is not the allowlisted goal" "${ABO^^}/0"
refused "case: Capital ${ABO}/0" "${ABO^}/0"
refused "case: upper-case spelling of the first token (a different token)" "SIG${CRA^^}HANDLER"
refused "case: lower-case spelling of the second token (a different token)" "sigh_$CRA"
refused "case: upper-case spelling of the phrase" "BODIES ""OF"
refused "case: capitalised phrase (the list is exact)" "Bodies ""of"

# --- 6. whole token, not substring ---------------------------------------------------------------------------
for t in "${D0164_ALLOW[@]}"; do
    refused "glued before: x$t" "x$t"
    refused "glued after: ${t}y" "${t}y"
    refused "glued both sides: x${t}y" "x${t}y"
    refused "underscore before: _$t" "_$t"
    refused "underscore after: ${t}_" "${t}_"
    refused "digit after: ${t}9" "${t}9"
done
refused "the goal with a glued letter is not the goal" "${ABO}/0x"
refused "the goal with a second digit is not the goal" "${ABO}/00"
refused "a token beside a glued one: the glued one stays" "${D0164_ALLOW[0]} x${D0164_ALLOW[0]}y"

# --- 6b. the `ABOed` ADD variant (audit D-0656 item 1: token ADDED beside the phrase, list not shortened) -------
# The phrase entry and the token entry are BOTH on the list (entries 9 and 10). A pure add would let the token delete
# `ABOed` inside `ABOed run9` (the phrase refuses those): d0164_filter carries D0164_GUARD (see dterm.sh) so the
# three "glued after" rows of the phrase still refuse. Each row below is named for that decision.
ABR="${ABO}ed run"
[ "${D0164_ALLOW[9]}" = "$ABR" ] && [ "${D0164_ALLOW[10]}" = "${ABO}ed" ] && ok "D-0656: the phrase entry AND the token entry are both on the list (add, not substitute)" || bad "D-0656: entries 9/10 are not the phrase and the token" "9: ${D0164_ALLOW[9]}  10: ${D0164_ALLOW[10]}"
allowed "D-0656: the phrase passes (its own boundary)" "an $ABR."
allowed "D-0656: the token alone passes" "the field ${ABO}ed is set"
allowed "D-0656: the token before a word that is not 'run'" "${ABO}ed twice"
allowed "D-0656: the token before 'run' preceded by a second space" "${ABO}ed  run9"
allowed "D-0656: the token twice" "${ABO}ed ${ABO}ed"
allowed "D-0656: the phrase followed by a space and a word" "${ABR} run9"
allowed "D-0656: the phrase at line end" "${ABR}"
refused "D-0656 glued after: ${ABR}y" "${ABR}y"
refused "D-0656 underscore after: ${ABR}_" "${ABR}_"
refused "D-0656 digit after: ${ABR}9" "${ABR}9"
refused "D-0656 glued after, upper-case letter: ${ABR}Y" "${ABR}Y"
refused "D-0656 glued after, inside a sentence" "the ${ABR}9 was set"
refused "D-0656 glued after, then the token alone (the line still refuses)" "${ABR}9 ${ABO}ed"
refused "D-0656 glued after, then the phrase (the line still refuses)" "${ABR}9 and ${ABR}"
refused "D-0656 glued after, behind a colon: the guard marker is not deleted by the token prolog:${ABO}" "prolog:${ABR}9"
refused "D-0656 glued before the token: x${ABO}ed" "x${ABO}ed"
refused "D-0656 the token glued after: ${ABO}edy" "${ABO}edy"
refused "D-0656 the token followed by an underscore: ${ABO}ed_" "${ABO}ed_"
refused "D-0656 the token followed by a digit: ${ABO}ed9" "${ABO}ed9"
refused "D-0656 the token in a longer word: ${ABO}edly" "${ABO}edly"
refused "D-0656 a strong term next to the token" "${ABO}ed $CRA"
# the guard step is part of the program the probe validates (a broken guard changes nothing on the probe line, so it
# is its own row): the program text carries the guard, ahead of the first token entry
case "$(d0164_prog)" in ":a;${D0164_GUARD};"*) ok "D-0656: the sed program starts with the guard step";; *) bad "D-0656: the sed program does not start with the guard step";; esac

# --- 7. the two call sites run one pipeline ------------------------------------------------------------------
FRAG='d0164_filter | grep -iE "$TERMS164"'
ADDED='d0164_added | d0164_filter'
for f in "githooks/pre-push" "prepush.sh"; do
    [ -f "$TOOLS/$f" ] || { bad "call site $f is missing"; continue; }
    n="$(grep -cF -- "$FRAG" "$TOOLS/$f")"
    m="$(grep -c -- '"\$TERMS164"' "$TOOLS/$f")"
    [ "$n" = 2 ] && ok "$f: two greps run the filter first, then -i (found $n)" || bad "$f: expected 2 of the pipeline '$FRAG', found $n"
    [ "$n" -gt 0 ] && [ "$m" = "$n" ] && ok "$f: no grep of \$TERMS164 outside the filtered pipeline" || bad "$f: $m uses of \$TERMS164, $n filtered"
    grep -qE '^[[:space:]]*TERMS164=' "$TOOLS/$f" && bad "$f defines a TERMS164 of its own (drift)" || ok "$f defines no term list of its own"
    [ "$(grep -cF -- "$ADDED" "$TOOLS/$f")" = 1 ] && ok "$f: the diff is read through d0164_added" || bad "$f: the diff is not read through d0164_added"
    grep -qF 'githooks/dterm.sh' "$TOOLS/$f" && ok "$f sources githooks/dterm.sh" || bad "$f does not source githooks/dterm.sh"
done
c="$(grep -cE '^TERMS164=' "$TOOLS/githooks/dterm.sh")"
[ "$c" = 1 ] && ok "dterm.sh defines TERMS164 once" || bad "dterm.sh defines TERMS164 $c times"
# the terms themselves are D-0164's six, unchanged
[ "$TERMS164" = "$SEG|$SIGS|$CRA|$ABO|$INV|$DIE|seg""fault|use-after""-free|heap-buf""fer|double ""free|memory cor""ruption" ] && ok "TERMS164 is D-0164's six terms plus the five of D-0652 (P4)" || bad "TERMS164 changed" "$TERMS164"

# --- 8. FAIL CLOSED (audit D-0652 item 1): a broken or missing `sed` makes the CALLER refuse -----------------------
# A filter that emits nothing is a silent refusal-bypass. Each row runs the very pipeline of the call sites
#   printf TEXT | d0164_filter | grep -iE "$TERMS164"
# in a child shell whose PATH holds ONLY the named tools (grep, cat, and sed: real, absent or a fake), and requires a
# refusal (the pipeline prints a line) for text that holds NO strong term and for text that holds only an
# allowlisted token: the cases that a broken filter would let through.
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/dterm_failclosed.XXXXXX")" || { echo "test_dterm: no scratch dir"; exit 3; }
trap 'rm -rf "$SCRATCH"' EXIT
REAL_SED="$(command -v sed)"; REAL_GREP="$(command -v grep)"; REAL_CAT="$(command -v cat)"; REAL_AWK="$(command -v awk)"
mkbin() {  # mkbin NAME — a PATH dir holding grep, cat and awk only
    local d="$SCRATCH/$1"; mkdir -p "$d" && ln -s "$REAL_GREP" "$d/grep" && ln -s "$REAL_CAT" "$d/cat" && ln -s "$REAL_AWK" "$d/awk" && printf '%s' "$d"
}
fake() {  # fake NAME BODY — a PATH dir with grep and a `sed` script with BODY ($REAL_SED is exported to it)
    local d; d="$(mkbin "$1")" && printf '#!/bin/sh\n%s\n' "$2" > "$d/sed" && chmod +x "$d/sed" && printf '%s' "$d"
}
export REAL_SED
# piped DIR TEXT — what the call sites' pipeline prints with PATH=DIR
piped() { local d="$1"; shift; PATH="$d" "$BASH" -c '. "$1"; shift; printf "%s\n" "$@" | d0164_filter | grep -iE "$TERMS164"' _ "$TOOLS/githooks/dterm.sh" "$@" 2>/dev/null; }
CLEANLINE="f(x) = x + 1 # an ordinary line"
ALLOWLINE="see ${D0164_ALLOW[0]} here"
fc_refused() {  # fc_refused LABEL DIR — clean text, allowlisted-only text and an empty line all refuse
    local l="$1" d="$2" o
    for txt in "$CLEANLINE" "$ALLOWLINE" ""; do
        if o="$(piped "$d" "$txt")" && [ -n "$o" ]; then ok "$l: refused for '${txt:0:24}'"; else bad "$l: NOT refused for '$txt'" "output: $o"; fi
    done
    o="$(piped "$d" "$CLEANLINE")"
    case "$o" in *"filter unavailable"*) ok "$l: the refusal says why (filter unavailable)";; *) bad "$l: the refusal text does not say why" "output: $o";; esac
}
BIN_REAL="$(mkbin real)"; ln -s "$REAL_SED" "$BIN_REAL/sed"
BIN_NONE="$(mkbin nosed)"
fc_refused "sed missing from PATH" "$BIN_NONE"
fc_refused "fake sed emits nothing, exit 0" "$(fake sed_silent 'cat > /dev/null; exit 0')"
fc_refused "fake sed emits nothing, exit 1" "$(fake sed_exit1 'cat > /dev/null; exit 1')"
fc_refused "fake sed exits 1 with no input read" "$(fake sed_exit1b 'exit 1')"
fc_refused "fake sed is the identity (the token is not removed)" "$(fake sed_identity 'cat')"
fc_refused "fake sed blanks every line" "$(fake sed_blank 'while IFS= read -r l; do echo; done')"
fc_refused "fake sed blanks the token-escape step (the plain sed call) and runs real sed for -E" "$(fake sed_noesc 'if [ "$1" = -E ]; then exec "$REAL_SED" "$@"; fi; echo; exit 0')"
BIN_NOAWK="$(mkbin noawk)"; ln -s "$REAL_SED" "$BIN_NOAWK/sed"; rm -f "$BIN_NOAWK/awk"
fc_refused "awk missing from PATH" "$BIN_NOAWK"
BIN_AWKID="$(mkbin awkid)"; ln -s "$REAL_SED" "$BIN_AWKID/sed"; rm -f "$BIN_AWKID/awk"; printf '#!/bin/sh\ncat\n' > "$BIN_AWKID/awk"; chmod +x "$BIN_AWKID/awk"
fc_refused "fake awk is the identity (no joined spelling is marked)" "$BIN_AWKID"
# real sed in a restricted PATH: the normal case still works (and proves the harness)
if [ -z "$(piped "$BIN_REAL" "$CLEANLINE")" ]; then ok "real sed, restricted PATH: a clean line passes"; else bad "real sed, restricted PATH: a clean line is refused"; fi
if [ -z "$(piped "$BIN_REAL" "$ALLOWLINE")" ]; then ok "real sed, restricted PATH: an allowlisted token passes"; else bad "real sed, restricted PATH: an allowlisted token is refused"; fi
if [ -z "$(piped "$BIN_REAL" "")" ]; then ok "real sed, restricted PATH: an empty line passes"; else bad "real sed, restricted PATH: an empty line is refused"; fi
o="$(piped "$BIN_REAL" "the $SEG of it")"; [ -n "$o" ] && ok "real sed, restricted PATH: a strong term refuses" || bad "real sed, restricted PATH: a strong term passes"
case "$o" in *"filter unavailable"*) bad "real sed: the sentinel was printed on a working filter";; *) ok "real sed: no sentinel on a working filter";; esac
# a sed that works for the probe but fails on the real stream (exit 1 after its output): the sentinel follows
BIN_LATE="$(fake sed_late 'if [ "$1" = -E ]; then t="$(cat)"; printf "%s\n" "$t" | "$REAL_SED" "$@"; case "$t" in *TRIGGER*) exit 1;; esac; exit 0; fi; exec "$REAL_SED" "$@"')"
o="$(piped "$BIN_LATE" "TRIGGER $CLEANLINE")"
case "$o" in *"filter unavailable"*) ok "sed that fails on the real stream: refused";; *) bad "sed that fails on the real stream: NOT refused" "output: $o";; esac
[ -z "$(piped "$BIN_LATE" "$CLEANLINE")" ] && ok "the same fake sed on a stream without the trigger passes (the row above is the exit status)" || bad "the late-fail fake refuses a stream without the trigger"
# the sentinel: holds a strong term (so the callers' grep matches it), is one line, comes once
if raw "$D0164_SENTINEL" > /dev/null; then ok "the sentinel matches TERMS164"; else bad "the sentinel does not match TERMS164: a silent pass"; fi
case "$D0164_SENTINEL" in *"filter unavailable"*) ok "the sentinel names the cause";; *) bad "the sentinel does not name the cause";; esac
n="$(piped "$BIN_NONE" "$CLEANLINE" "$CLEANLINE" "$CLEANLINE" | wc -l)"
[ "$n" = 1 ] && ok "a three-line stream with sed missing: one sentinel line (the stream is drained)" || bad "sentinel lines for a three-line stream: $n"
# the call sites' captured form:   x="$(... | d0164_filter | grep -iE ...)"   is non-empty on a broken sed
x="$(PATH="$BIN_NONE" "$BASH" -c '. "$1"; x="$(printf "%s\n" "$2" | d0164_filter | grep -iE "$TERMS164")"; [ -n "$x" ] && echo REFUSED' _ "$TOOLS/githooks/dterm.sh" "$CLEANLINE" 2>/dev/null)"
[ "$x" = REFUSED ] && ok "the call sites' captured form is non-empty with sed missing" || bad "the captured form is empty with sed missing"

# --- the filesex.pl phrase: the whole phrase passes, nothing shorter, longer or glued does ----------------------
allowed "filesex.pl: the phrase inside a comment line" "%  using / to separate seg""ments in the path.  See"
refused "filesex.pl phrase: the bare word" "the seg""ments"
refused "filesex.pl phrase: the singular" "to separate seg""ment in the path"
refused "filesex.pl phrase: a shorter phrase" "separate seg""ments in memory"
refused "filesex.pl phrase: other words before it" "move seg""ments in the path"
refused "filesex.pl phrase: a word character glued after it" "separate seg""ments in the paths"
refused "filesex.pl phrase: a word character glued before it" "unseparate seg""ments in the path"
refused "filesex.pl phrase: another strong term beside it" "separate seg""ments in the path, then a cra""sh"

# --- D-1362 (2026-12-10): PL_abo''rt_hook, PL_abo''rt_unhook, cleanAbo''rtHooks as whole tokens (rows "D1362-*") ----------
PAH='PL_abo''rt_hook'; PAU='PL_abo''rt_unhook'; CAH='cleanAbo''rtHooks'
allowed "D1362-a1: $PAH alone on a line" "$PAH"
allowed "D1362-a2: $PAU alone on a line" "$PAU"
allowed "D1362-a3: $CAH alone on a line" "$CAH"
refused "D1362-b1: the bare word next to another strong term" "$ABO $CRA"
refused "D1362-b2: the bare word alone" "$ABO"
refused "D1362-b3: another strong term beside $PAH" "$PAH $CRA"
refused "D1362-b4: the bare word beside $CAH" "$CAH $ABO"
refused "D1362-c1: ${PAH}X" "${PAH}X"
refused "D1362-c2: x${PAH}" "x${PAH}"
refused "D1362-c3: ${PAH}_x" "${PAH}_x"
refused "D1362-c4: ${CAH}X" "${CAH}X"
refused "D1362-c5: ${PAU}X" "${PAU}X"
refused "D1362-c6: x${CAH}" "x${CAH}"
refused "D1362-c7: x${PAU}" "x${PAU}"
refused "D1362-c8: the prefix PL_${ABO}_ alone is not a token" "PL_${ABO}_x"
D1362LINE="- A \`cleanupInitialiseHooks\`, B \`PL_initialise_hook\`, B \`${PAH}\`, B \`${PAU}\`, B \`${CAH}\`: foreign hook lists, NOT PORTED until FLI1 (brief)."
allowed "D1362-d1: the real foreign-hook-list line passes" "$D1362LINE"
refused "D1362-d2: the same line plus the word $CRA" "$D1362LINE $CRA"

# --- D-1367 item 3 (2026-12-10): six more whole tokens (rows "D1367-*") --------------------------------------------------
# PL_abo''rt_process, close_on_abo''rt, abo''rt_sig, _abo''rt_head, EXCEPT_ABO''RT, printCra''shContext; NOT the head field's
# longer name without the underscore, no `:`-prefixed bare word, no bare word. (Each token also runs the generic loops above.)
NPAP='PL_abo''rt_process'; NCOA='close_on_abo''rt'; NASG='abo''rt_sig'; NAHD='_abo''rt_head'; NEXA='EXCEPT_ABO''RT'; NPCC='printCra''shContext'
allowed "D1367-a1: $NPAP alone on a line" "$NPAP"
allowed "D1367-a2: $NCOA alone on a line" "$NCOA"
allowed "D1367-a3: $NASG alone on a line" "$NASG"
allowed "D1367-a4: $NAHD alone on a line" "$NAHD"
allowed "D1367-a5: $NEXA alone on a line" "$NEXA"
allowed "D1367-a6: $NPCC alone on a line" "$NPCC"
allowed "D1367-a7: $NCOA after a colon (an atom in Julia code)" "sym(:$NCOA)"
allowed "D1367-a8: $NAHD after a field dot" "LD->fli.$NAHD = x"
# the bare word and its Julia spellings still refuse; the quoted string entry is the one existing "abo''rt" entry
refused "D1367-b1: the bare word in Julia code" "x = $ABO(y)"
refused "D1367-b2: the atom :$ABO" "sym(:$ABO)"
refused "D1367-b3: the bare word beside a new token" "$NCOA $ABO"
refused "D1367-b4: the head field without the underscore is not a token" "LD->fli.${ABO}_head"
refused "D1367-b5: another strong term beside $NEXA" "$NEXA $SEG"
# a prefix or a suffix identifier character keeps the text: close_on_abo''rt on both sides, one of each for the others
refused "D1367-c1: x$NCOA" "x$NCOA"
refused "D1367-c2: ${NCOA}X" "${NCOA}X"
refused "D1367-c3: _$NCOA" "_$NCOA"
refused "D1367-c4: ${NCOA}9" "${NCOA}9"
refused "D1367-c5: x$NPAP" "x$NPAP"
refused "D1367-c6: ${NPAP}X" "${NPAP}X"
refused "D1367-c7: x$NASG" "x$NASG"
refused "D1367-c8: ${NASG}_x" "${NASG}_x"
refused "D1367-c9: x$NAHD" "x$NAHD"
refused "D1367-c10: ${NAHD}y" "${NAHD}y"
refused "D1367-c11: X$NEXA" "X$NEXA"
refused "D1367-c12: ${NEXA}S" "${NEXA}S"
refused "D1367-c13: x$NPCC" "x$NPCC"
refused "D1367-c14: ${NPCC}s" "${NPCC}s"

# --- D-1456 item 1 (2026-12-14): the C macro GCREQUEST_ABO''RT and ONE exact tracer-help line (rows "D1456-*") ---------------
# The macro is a whole token (pl-thread.h:73); the line is the rendered help row of pl-trace.c:908/946 that
# test_thr_a9_swipl.jl pins. No bare word, no phrase entry, no regex. (Each entry also runs the generic loops above.)
GCA='GCREQUEST_ABO''RT'
HLINE="a                 ${ABO} to toplevel     | A              alternatives"
allowed "D1456-a1: $GCA alone on a line" "$GCA"
allowed "D1456-a2: $GCA in a Julia test line" "@test t2.gc_requests == (LK.GCREQUEST_CGC | LK.$GCA)"
allowed "D1456-a3: $GCA in a const row with a trailing comment" "const $GCA = 4   # the 0x04 request"
allowed "D1456-a4: the help line alone" "$HLINE"
allowed "D1456-a5: the help line as the test file pins it" "        \"$HLINE\\n\","
refused "D1456-b1: the bare word beside $GCA" "$GCA $ABO"
refused "D1456-b2: another strong term beside $GCA" "$GCA $SEG"
refused "D1456-b3: the bare word of the help text" "the $ABO of the run"
refused "D1456-b4: the phrase alone" "${ABO} to toplevel"
# D-1616 admits the whole quoted literal of pl-trace.c:908, which D-1456 had refused inside its table row
allowed "D1456-b5: the quoted literal in the table row of pl-trace.c (D-1616)" "    { \"a\", \"${ABO} to toplevel\" },"
refused "D1456-b5x: the same row with the literal altered" "    { \"a\", \"${ABO} to toplevel \" },"
refused "D1456-b6: the help line with one space of padding fewer" "a                ${ABO} to toplevel     | A              alternatives"
refused "D1456-b7: the help line with the padding after the phrase altered" "a                 ${ABO} to toplevel    | A              alternatives"
refused "D1456-b8: the help line with a different right key" "a                 ${ABO} to toplevel     | B              alternatives"
refused "D1456-b9: the left half of the help line only" "a                 ${ABO} to toplevel"
refused "D1456-b10: another strong term beside the help line" "$HLINE $CRA"
refused "D1456-b11: the help line, then the bare word" "$HLINE $ABO"
refused "D1456-b12: the help line with the phrase in upper case" "a                 ${ABO^^} to toplevel     | A              alternatives"
refused "D1456-c1: x$GCA" "x$GCA"
refused "D1456-c2: ${GCA}X" "${GCA}X"
refused "D1456-c3: _$GCA" "_$GCA"
refused "D1456-c4: ${GCA}9" "${GCA}9"
refused "D1456-c5: the help line glued after (alternativesy)" "${HLINE}y"
refused "D1456-c6: the help line glued after (a digit)" "${HLINE}9"
refused "D1456-c7: the help line glued before (xa)" "x$HLINE"
refused "D1456-c8: the help line glued before (an underscore)" "_$HLINE"
refused "D1456-c9: the help line with a second A glued before the first key (aa)" "a$HLINE"

# --- D-1616 (2026-12-22): nine whole upstream tokens (rows "D1616-t*") and the joined-pieces rule (rows "D1616-j*") --------
# (the token comes from SPEC, the test's own list: a token dropped from dterm.sh fails its own row)
for i in $(seq 24 32); do
    t="${SPEC[$i]}"
    allowed "D1616-t$i: the plain allowlisted token passes: $t" "  x = $t,"
    refused "D1616-g$i: the token glued into a longer name: $t" "  my${t}Longer"
done
allowed "D1616-v2: a plain allowlisted token passes" "return PL_TRACE_ACTION_ABO""RT"
refused "D1616-v3: an unlisted plain word is refused" "return TRACE_ABO""RT"
refused "D1616-v1: the joined form is refused (Julia *)" '("a", "ab" * "ort to toplevel"),'
refused "D1616-j1: no spaces around the operator" 'x = "ab"*"ort"'
refused "D1616-j2: shell adjacent single quotes" "W='ab''ort'"
refused "D1616-j3: shell adjacent mixed quotes" "W='ab'\"ort\""
refused "D1616-j4: Python adjacency" 'w = "ab" "ort"'
refused "D1616-j5: Python +" 'w = "ab" + "ort"'
refused "D1616-j6: three pieces" 'w = "a" * "bo" * "rt"'
refused "D1616-j7: string()" 'string("ab", "ort")'
refused "D1616-j8: string() after a variable" 'string(x, "seg", "ment")'
refused "D1616-j9: join()" 'join(["cra", "sh"])'
refused "D1616-j10: escaped quotes inside a string" "old='x = \\\"ab\\\" * \\\"ort\\\"'"
refused "D1616-j11: a term of two words" 'w = "dies " * "of it"'
refused "D1616-j12: the joined form of an allowlisted text" '"a                 ab" * "ort to toplevel     | A              alternatives"'
refused "D1616-j13: a joined spelling beside an allowlisted token" 'PL_TRACE_ACTION_ABO''RT, "cra" * "sh"'
clean "D1616-k1: a comma list outside string()/join() is not a join" 'x = ("cra", "sh")'
clean "D1616-k2: joined pieces that spell no term" 'w = "set" * "up" * string("a", "b")'
case "$(hits 'w = "ab" * "ort"')" in *"joined pieces"*) ok "D1616-k3: the refusal says why";; *) bad "D1616-k3: the refusal does not say why";; esac

# --- D-1619 (2026-12-22): twelve more exact entries (rows "D1619-*") --------------------------------------------
for i in $(seq 33 44); do
    t="${SPEC[$i]}"
    allowed "D1619-t$i: the plain allowlisted token passes: $t" "  x = $t,"
    refused "D1619-g$i: the token glued into a longer name: $t" "  my${t}Longer"
done
# the same word in other text is still refused
refused "D1619-v1: a longer macro name" "PL_ACTION_${ABO}S"
refused "D1619-v2: the lower-case spelling of the macro" "pl_action_${ABO}"
refused "D1619-v3: another message of the same start" "PL_api_error(\"$INV \$t (gone)\")"
refused "D1619-v4: the message without its quotes" "$INV \$t (freed)"
refused "D1619-v5: the message with another variable" "\"$INV \$u (freed)\""
refused "D1619-v6: the signal name alone" "    # $SIGS"
refused "D1619-v7: the signal name after another line of code" "    sig == 11 && return false                           # $SIGS"
refused "D1619-v8: the signal name in prose of is_fatal_signal" "SIGFPE 8, $SIGS 11, SIGBUS 7"
refused "D1619-v9: the comment alone" "    # ${ABO}()"
refused "D1619-v10: the comment after another call" "    _halt_exit!(gd, 128 + 9)                        # ${ABO}()"
refused "D1619-v11: the call in prose" "as \`${ABO}()\` does"
refused "D1619-v12: the listed line beside an unlisted word" "_halt_exit!(gd, 128 + 6)                        # ${ABO}() ${ABO}"
refused "D1619-v13: a field name that holds a listed name" "gd.printCra""shContext_active"
# joined spellings of the new entries stay refused
refused "D1619-j1: the macro in joined pieces" 'x = "PL_ACTION_ABO" * "RT"'
refused "D1619-j2: the message in joined pieces" 'm = "\"invalid term" * "_t $t (freed)\""'
refused "D1619-j3: the signal name in joined pieces" 's = "SIG" * "SEGV"'
refused "D1619-j4: the commented line in joined pieces" 's = "_halt_exit!(gd, 128 + 6)  # ab" * "ort()"'

# --- D-1620 (2026-12-22): three more exact entries (rows "D1620-*") ---------------------------------------------
for i in $(seq 45 47); do
    t="${SPEC[$i]}"
    allowed "D1620-t$i: the plain allowlisted token passes: $t" "  x = $t,"
    refused "D1620-g$i: the token glued into a longer name: $t" "  my${t}Longer"
done
allowed "D1620-u1: the field as the port reads it" "    if gd.printCra""shContext_running"
refused "D1620-v1: a near-miss field name" "gd.printCra""shContext_runs"
refused "D1620-v2: the field name in another case" "gd.printcra""shcontext_running"
refused "D1620-v3: the listed field beside an unlisted word" "gd.printCra""shContext_running  # after a $CRA"
refused "D1620-v4: the escaped literal without its second word" "\"Recursive $CRA; omitting report\\\\n\\\""
refused "D1620-v5: the usage line of another option" "-toplevel goal   (Prolog) $ABO goal"
refused "D1620-v6: the usage line's description alone" "(Prolog) $ABO toplevel goal"
refused "D1620-j1: the field name in joined pieces" 's = "printCra" * "shContext_running"'
refused "D1620-j2: the usage line in joined pieces" 's = "-toplevel goal   (Prolog) ab" * "ort toplevel goal"'

# --- 2026-12-22, by the rule of D-1620: the label of sigCra''shHandler's two calls (rows "LABEL-*") ---------------
t="${SPEC[48]}"
allowed "LABEL-t: the plain allowlisted token passes: $t" "    save_backtrace($t)"
allowed "LABEL-u: the second call as the port has it" "    printCra""shContext(gd, ld, $t)"
refused "LABEL-v1: the word without its quotes" "    save_backtrace($CRA)"
refused "LABEL-v2: a longer word in the quotes" "    save_backtrace(\"${CRA}ed\")"
refused "LABEL-v3: the word beside another one in the quotes" "    save_backtrace(\"$CRA report\")"
refused "LABEL-v4: the listed label beside an unlisted word" "    save_backtrace($t)  # after a $CRA"
refused "LABEL-j1: the label in joined pieces" 's = "cra" * "sh"'

# --- 2026-12-23, by the rule of D-1620: names and comments of packages/clib (rows "CLIB-*") ----------------------
SEGM="seg""ment"
for i in $(seq 49 60); do
    t="${SPEC[$i]}"
    allowed "CLIB-t$i: the plain allowlisted token passes: $t" "  x $t "
    refused "CLIB-g$i: the token glued into a longer name: $t" "  my${t}Longer"
done
refused "CLIB-v1: the word alone" "the last $SEGM of the path"
refused "CLIB-v2: a near-miss function name" "remove_first_$SEGM(s, 0, 1)"
refused "CLIB-v3: another atom call of the word" "mk_sym(T, :${SEGM}s)"
refused "CLIB-v4: the atom without its call" "x = :$SEGM"
refused "CLIB-v5: another resource comment" "size of code-$SEGM (bytes)"
refused "CLIB-v6: another sentence of the time comment" "throw/1 to $ABO all"
refused "CLIB-v7: another errno name" ":conn${ABO}ed"
refused "CLIB-v8: a listed name beside an unlisted word" "remove_last_$SEGM(s, 0, 1)  # the $SEGM"
refused "CLIB-v9: the same call with other arguments" "enc($SEGM, 'x', B)"
refused "CLIB-j1: a listed name in joined pieces" 's = "remove_last_seg" * "ment"'
# --- 2026-12-24, the owner's word: nine fixed upstream names outside upstream's own files (rows "NINE-*") ----------------
for i in $(seq 61 69); do
    t="${SPEC[$i]}"
    allowed "NINE-t$i: the plain allowlisted text passes: $t" "  x $t "
    refused "NINE-g$i: the text glued into a longer name: $t" "  my${t}Longer"
    refused "NINE-w$i: the text beside an unlisted word: $t" "  x $t  # the $ABO of a $SEGM"
done
refused "NINE-v1: the function name without its second half" "${ABO}_txn(db)"
refused "NINE-v2: another native of the same class" "Java_org_jpl7_fli_Prolog_$ABO"
refused "NINE-v3: the native's name without its quotes" "action_$ABO"
refused "NINE-v4: a longer name in the quotes" "\"action_${ABO}ed\""
refused "NINE-v5: the comparison with another variable" "_sym_is(x, :$SEGM)"
refused "NINE-v6: the comparison with another atom" "_sym_is(w, :${SEGM}s)"
refused "NINE-v7: another warning of that function" "\"WARNING: $ABO due to stack overflow\\n\""
refused "NINE-v8: the warning's words without their literal" "mapped exception to $ABO due to stack overflow"
refused "NINE-v9: another fatal message" "\"Cannot wrap $ABO\\n\""
refused "NINE-v10: another event constant" "PLEV_${ABO}ED"
refused "NINE-v11: another test predicate" "test_${SEGM}_message"
refused "NINE-v12: the predicate with another arity" "${SEGM}_to_template/3"
refused "NINE-v13: the words alone" "the $ABO, the $SEGM"
refused "NINE-j1: a listed name in joined pieces" 's = "abo" * "rt_transaction"'

# d0164_added: the two exempt paths are exempt from the joined rule only, by exact path
mkdiff() { printf 'diff --git a/%s b/%s\n--- a/%s\n+++ b/%s\n@@ -0,0 +1 @@\n' "$1" "$1" "$1" "$1"; shift; printf '+%s\n' "$@"; }
dhits() { d0164_added | d0164_filter | grep -iE "$TERMS164"; }
JOINED='w = "ab" * "ort"'
for p in tools/githooks/dterm.sh tools/test_dterm.sh; do
    mkdiff "$p" "$JOINED" | dhits > /dev/null && bad "D1616-x1: joined pieces refused in exempt $p" || ok "D1616-x1: joined pieces pass in $p"
    mkdiff "$p" "the $ABO" | dhits > /dev/null && ok "D1616-x2: a plain term still refuses in $p" || bad "D1616-x2: a plain term passes in $p"
done
for p in tools/githooks/pre-push tools/test_dterm.sh.bak x/tools/test_dterm.sh src/pl-trace.jl; do
    mkdiff "$p" "$JOINED" | dhits > /dev/null && ok "D1616-x3: joined pieces refused in $p" || bad "D1616-x3: joined pieces pass in $p"
done
mkdiff src/a.jl "++ b/tools/test_dterm.sh" "$JOINED" | dhits > /dev/null && ok "D1616-x4: an added line that looks like a header exempts nothing" || bad "D1616-x4: a content line spoofs the exempt path"
{ mkdiff tools/test_dterm.sh "x"; mkdiff src/a.jl "$JOINED"; } | dhits > /dev/null && ok "D1616-x5: the exemption ends with its file" || bad "D1616-x5: the exemption leaks into the next file"
mkdiff src/a.jl "++x the $ABO" | dhits > /dev/null && ok "D1616-x6: an added line that starts with a plus is read" || bad "D1616-x6: an added line that starts with a plus is skipped"

# --- 2026-12-25, the owner's word: exact lines, each in the file of its path (rows "LINE-*") -------------------------------
# The test's own list, so that an entry dropped from dterm.sh fails its own rows. All lines of one kind go through d0164_added in
# one diff, one file section each; what it prints is what the scan reads. Then every line it printed must still be a hit.
LSPEC=(
    'packages/xpce/src/gra/arc.jl:    cx = div(sx + ex + 1, 2)       # center of seg''ment line'
    'packages/xpce/src/gra/bezier.jl:compute_points_bezier), then test the event point against each seg''ment using distanceLineToPoint.  Passes if any seg''ment'
    'packages/xpce/src/gra/graphical.jl:        NAME_draw, "Draw line seg''ment from (X1,Y1) to (X2,Y2)"'
    'packages/xpce/src/gra/line.jl:`extended` is 0, the distance to the line-seg''ment between the two points.'
    'packages/xpce/src/gra/line.jl:@pce function getDistanceLine(ln::Line, obj::PceAny, seg''ment::BoolObj)::PceInt'
    'packages/xpce/src/gra/line.jl:        extended = seg''ment != OFF'
    'packages/xpce/src/gra/line.jl:const T_distance_line = ["to=graphical|point|event", "seg''ment=[bool]"]'
    'packages/xpce/src/gra/line.jl:    SM(NAME_end, 1, "point", endLine, NAME_tip, "Set end-point of line seg''ment"),'
    'packages/xpce/src/gra/line.jl:    SM(NAME_start, 1, "point", startLine, NAME_tip, "Set start-point of line seg''ment"),'
    'packages/xpce/src/gra/path.jl:# PORT: path.c getSeg''mentPath'
    'packages/xpce/src/gra/path.jl:@pce function getSeg''mentPath(p::Path, pos::Point, accept::PceInt)::Union{Nothing, Point}'
    'packages/xpce/src/gra/path.jl:# PORT: path.c T_seg''ment as T_seg''ment_path'
    'packages/xpce/src/gra/path.jl:const T_seg''ment_path = ["near=point|event", "accept=[0..]"]'
    'packages/xpce/src/gra/path.jl:        NAME_seg''ment, 2, "point", T_seg''ment_path, getSeg''mentPath,'
    'packages/xpce/src/gra/path.jl:        NAME_event, "Return start-point of closest line-seg''ment"'
    'packages/xpce/src/gra/pathseg.jl:# Path seg''ments.  A path'\''s <-points is a chain of points.  A plain point is a straight line to it from the previous point.'
    'packages/xpce/src/gra/visual.jl:        NAME_abo''rt, "Send a ->reset to all contained objects"),'
    'packages/xpce/src/h/graphics.jl:# PORT: graphics.h iseg''ment'
    'packages/xpce/src/h/graphics.jl:mutable struct iseg''ment'
    'packages/xpce/src/h/interface.jl:# PORT: interface.h HOST_ABO''RT'
    'packages/xpce/src/h/interface.jl:const HOST_ABO''RT = 6               # abo''rt, return to toplevel'
    'packages/xpce/src/h/names.jl:const NAME_abo''rt = BUILTIN_NAME("abo''rt")'
    'packages/xpce/src/h/names.jl:const NAME_cra''sh = BUILTIN_NAME("cra''sh")'
    'packages/xpce/src/h/names.jl:const NAME_seg''ment = BUILTIN_NAME("seg''ment")'
    'packages/xpce/src/h/names.jl:const NAME_seg''mentBackground = BUILTIN_NAME("seg''ment_background")'
    'packages/xpce/src/h/names.jl:const NAME_seg''mentBorder = BUILTIN_NAME("seg''ment_border")'
    'packages/xpce/src/h/names.jl:const NAME_seg''mentPressed = BUILTIN_NAME("seg''ment_pressed")'
    'packages/xpce/src/ker/trace.jl:    writef(" a\t\tabo''rt\t\tAbo''rt to host-language toplevel\n")'
    'packages/xpce/src/ker/trace.jl:            if hostAction(HOST_ABO''RT) == 0'
    'packages/xpce/src/ker/trace.jl:                sendPCE(HostObject(), NAME_abo''rt)'
    'packages/xpce/src/men/menu.jl:# PORT: menu.c seg''ment_radius'
    'packages/xpce/src/men/menu.jl:@pce function seg''ment_radius(m::Menu)::Int'
    'packages/xpce/src/men/menu.jl:        fill = getClassVariableValueObject(m, NAME_seg''mentPressed)'
    'packages/xpce/src/men/menu.jl:        fill = getClassVariableValueObject(m, NAME_seg''mentBackground)'
    'packages/xpce/src/men/menu.jl:        border = getClassVariableValueObject(m, NAME_seg''mentBorder)'
    'packages/xpce/src/men/menu.jl:    r_smooth_box(x, y, w, h, seg''ment_radius(m), fill)'
    'packages/xpce/src/men/menu.jl:    old = r_colour(getClassVariableValueObject(m, NAME_seg''mentBorder))'
    'packages/xpce/src/men/menu.jl:            bg = getClassVariableValueObject(m, NAME_seg''mentPressed)'
    'packages/xpce/src/men/menu.jl:            r = seg''ment_radius(m) - 1'
    'packages/xpce/src/men/menu.jl:    bg = getClassVariableValueObject(m, NAME_seg''mentBackground)'
    'packages/xpce/src/men/menu.jl:    r_smooth_box(x, y, w, h, seg''ment_radius(m), bg)'
    'packages/xpce/src/men/menu.jl:        r = seg''ment_radius(m)'
    'packages/xpce/src/men/menu.jl:        "Fill of a selected radio button, check box or seg''ment"'
    'packages/xpce/src/men/menu.jl:        NAME_seg''mentBackground, "colour", "ui_button_background",'
    'packages/xpce/src/men/menu.jl:        NAME_seg''mentBorder, "colour", "ui_separator",'
    'packages/xpce/src/men/menu.jl:        "Outline of a choice menu and the lines between its seg''ments"'
    'packages/xpce/src/men/menu.jl:        NAME_seg''mentPressed, "colour", "ui_button_pressed",'
    'packages/xpce/src/men/menu.jl:        "Fill of a seg''ment of a choice menu while pressed"'
    'packages/xpce/src/men/menubar.jl:    SM(NAME_reset, 0, nothing, resetMenuBar, NAME_abo''rt, "Reset menubar after an abo''rt"),'
    'packages/xpce/src/men/popup.jl:    SM(NAME_reset, 0, nothing, resetPopup, NAME_reset, "Close popup after an abo''rt")'
    'packages/xpce/src/men/textitem.jl:        NAME_abo''rt, "Remove completer"'
    'packages/xpce/src/men/textitem.jl:    SM(NAME_reset, 0, nothing, quitCompleterDialogItem, NAME_abo''rt, "Remove completer"),'
    'packages/xpce/src/msg/var.jl:    IV(NAME_GlobalValue, "any", IV_GET, NAME_abo''rt, "Global value of the var")'
    'packages/xpce/src/sdl/sdlaudio.jl:SDL_sound'\''s CoreAudio decoder (macOS) cra''shes on a NULL extension, so we pass "" if there is none.  An extension that matches no decoder'
    'packages/xpce/src/sdl/sdlcamera.jl:# Like the MJPG of many webcams, the JPEG has no Huffman tables (DHT seg''ments): the decoder must use the standard tables, which'
    'packages/xpce/src/sdl/sdldraw.jl:# PORT: sdldraw.c r_3d_seg''ments'
    'packages/xpce/src/sdl/sdldraw.jl:@pce function r_3d_seg''ments('
    'packages/xpce/src/sdl/sdldraw.jl:    n::Int, s::AbstractVector{iseg''ment}, e::Elevation, light::Int'
    'packages/xpce/src/sdl/sdldraw.jl:# PORT: sdldraw.c distance_seg''ment_point'
    'packages/xpce/src/sdl/sdldraw.jl:function distance_seg''ment_point('
    'packages/xpce/src/sdl/sdldraw.jl:        dist = distance_seg''ment_point(cx, cy, nx, ny, x, y)'
    'packages/xpce/src/sdl/sdlvideo.jl:    interrupt::Threads.Atomic{Int}     # abo''rt blocking calls'
    'packages/xpce/src/sdl/vid_ffmpeg.jl:few short seg''ments.'
    'packages/xpce/src/sdl/vid_ffmpeg.jl:            av_dict_set(d, "hls_flags", "delete_seg''ments", 0)'
    'packages/xpce/src/txt/editor.jl:    abo''rtIsearchEditor(e, OFF)'
    'packages/xpce/src/txt/editor.jl:# PORT: editor.c abo''rtIsearchEditor'
    'packages/xpce/src/txt/editor.jl:@pce function abo''rtIsearchEditor(e::Editor, save_mark::BoolObj)::status'
    'packages/xpce/src/txt/editor.jl:        abo''rtIsearchEditor(e, save_mark)'
    'packages/xpce/src/txt/editor.jl:        abo''rtIsearchEditor(e, OFF)'
    'packages/xpce/src/txt/keybinding.jl:        NAME_abo''rt, "Reset <-receiver and <-prefix"),'
    'packages/xpce/src/txt/terminal_2.jl:    # abo''rt: give back view and hit'
    'packages/xpce/src/txt/terminal_5.jl:            # Count characters in this same-flags + same-armed seg''ment and build its UTF-8 span. Wide-char placeholders (code==0)'
    'packages/xpce/src/txt/terminal_5.jl:            # inherit the preceding cell'\''s flags and are skipped in the UTF-8 output. We walk both the char array (seg''ment) and'
    'packages/xpce/src/txt/terminal_5.jl:            seg''ment = 0'
    'packages/xpce/src/txt/terminal_5.jl:            while seg''ment < left'
    'packages/xpce/src/txt/terminal_5.jl:                cell = s[seg''ment + 1]'
    'packages/xpce/src/txt/terminal_5.jl:                # status; keep them in the current seg''ment so a wide glyph and its placeholder share one r_clear + paint_chunks'
    'packages/xpce/src/txt/terminal_5.jl:                    cell_armed = start + seg''ment >= armed_from && start + seg''ment < armed_to'
    'packages/xpce/src/txt/terminal_5.jl:                seg''ment += 1'
    'packages/xpce/src/txt/terminal_5.jl:            cx[] = trunc(Int, cx[] + chars_columns(s, seg''ment) * b.cw)'
    'packages/xpce/src/txt/terminal_5.jl:                    while ci < seg''ment'
    'packages/xpce/src/txt/terminal_5.jl:                        while ci < seg''ment && s[ci + 1].flags.width == 0 &&'
    'packages/xpce/src/txt/terminal_5.jl:                s, seg''ment, text[t:(ut - 1)], ulen, x0, ty, ty - b.cb, b.ch, icw, font,'
    'packages/xpce/src/txt/terminal_5.jl:            start += seg''ment'
    'packages/xpce/src/txt/terminal_5.jl:Sum display column widths for `len` text_char_terminal cells. Used by the paint loop for fixed-font line seg''ments where each cell may have a'
    'packages/xpce/src/txt/textbuffer.jl:        nbreaks < MAX_WORDS - 1 && (nbreaks += 1)      # avoid cra''sh'
    'packages/xpce/src/txt/textbuffer.jl:        for seg''ment in 0:2'
    'packages/xpce/src/txt/textimage.jl:        DEFAULT, "Reset <-pointed after an abo''rt"),'
    'packages/xpce/src/win/window.jl:    SM(NAME_reset, 0, nothing, resetWindow, DEFAULT, "Reset window after an abo''rt"),'
    'packages/xpce/test/booted_menus.jl:    (:ClassMenu, X.NAME_seg''mentBackground, c("choice_bg")),'
    'packages/xpce/test/booted_menus.jl:    (:ClassMenu, X.NAME_seg''mentBorder, c("choice_border")),'
    'packages/xpce/test/booted_menus.jl:    (:ClassMenu, X.NAME_seg''mentPressed, c("choice_pressed")),'
    'packages/libedit/libedit4pl-win.jl:    w.get_overlapped_result(hPipe, ov, true)                    # ERROR_OPERATION_ABO''RTED'
    'packages/xpce/test/test_menu.jl:    @test place(m, member(m, 2)) == (68, 0, 68, 20) && X.seg''ment_radius(m) == 6'
    'packages/xpce/test/test_sdldraw.jl:    @test X.distance_seg''ment_point(0.0, 0.0, 10.0, 0.0, 5.0, 3.0) == 3'
    'packages/xpce/test/test_sdldraw.jl:    @test X.distance_seg''ment_point(0.0, 0.0, 10.0, 0.0, 13.0, 4.0) == 5'
    'packages/xpce/test/test_sdldraw.jl:    @test X.distance_seg''ment_point(1.0, 1.0, 1.0, 1.0, 4.0, 5.0) == 5'
    'packages/xpce/test/test_sdldraw.jl:        s = [X.iseg''ment(2, 3, 8, 3), X.iseg''ment(8, 3, 8, 9), X.iseg''ment(8, 9, 14, 9)]'
    'packages/xpce/test/test_sdldraw.jl:        px = drawing(() -> X.r_3d_seg''ments(2, s, elevation(1), 0))'
    'packages/xpce/test/test_trace.jl:        "\nXPCE Tracer options:\n a\t\tabo''rt\t\tAbo''rt to host-language toplevel\n", out'
    'packages/xpce/test/test_vid_ffmpeg.jl:        ["hls_time" => "2", "hls_list_size" => "6", "hls_flags" => "delete_seg''ments"]'
    'src/pl-ext.jl:# NOT PORTED: `pl_cra''sh` (`#if O_DEBUG`), which writes to address 0 to show how the system reacts.'
    'packages/ssl/test_ssl.pl:'$'\t''    thread_signal(Id, abo''rt),'
    'packages/ssl/test_ssl.pl:abo''rt_verify_hook(_,_,_,_,Error):-'
    'packages/ssl/test_ssl.pl:test('\''Confirm that a failure in the verification callback triggers a connection abo''rt'\'', Status = error(_)):-'
    'packages/ssl/test_ssl.pl:test('\''Confirm that an exception in the verification callback triggers a connection abo''rt'\'', Status = error(_)):-'
    'packages/ssl/test_ssl.pl:    do_verification_test(17, try_ssl_client('\''www.example.com'\'', abo''rt_verify_hook), _, Status).'
    'tools/package_blobs.txt:100644 blob 671f5908fd748a79754c2bf660df6d9eb0ecf20e'$'\t''packages/xpce/prolog/lib/trace/icons/abo''rt.svg'
    'packages/clib/nonblockio.jl:        Libc.ENETUNREACH => :enetunreach, Libc.ECONNABO''RTED => :econnabo''rted,'
    'test/core_lang/test_s13divwam_print_wb.jl:# fails counts as printed, pl-error.c:1054-1057) and the more urgent of the two balls stays pending: the abo''rt'
    'test/core_lang/test_s13divwam_print_wb.jl:    # an abo''rt: its class is above the pending error/2'\''s, so it replaces it in `exception_bin` (pl-fli.c PL_raise_exception,'
    'test/core_lang/test_s13divwam_print_wb.jl:    abo''rt = LK.mk_expr(_DWP, _DWP[LK.mk_sym(_DWP, :unwind), LK.mk_sym(_DWP, :abo''rt)])'
    'test/core_lang/test_s13divwam_print_wb.jl:    body = LK.mk_expr(_DWP, _DWP[LK.mk_sym(_DWP, :throw), abo''rt])'
    'test/core_lang/test_s13divwam_print_wb.jl:    @test text == "Could not print message for exception:\n\tunwind(abo''rt)\n"'
    'packages/xpce/src/ker/debug.jl:        msg = "Seg''mentation violation"'
    'packages/xpce/src/ker/self.jl:# PORT: self.c cra''shPce'
    'packages/xpce/src/ker/self.jl:@pce function cra''shPce(pce::Pce)::status'
    'packages/xpce/src/ker/self.jl:        NAME_cra''sh, 0, nothing, cra''shPce,'
    'packages/xpce/src/ker/self.jl:        NAME_debugging, "Write in an illegal address to force a cra''sh"'
    'src/pl-alloc.jl:            "ERROR: Out of global-stack.\nERROR: No room for exception term.  Abo''rting.\n"'
    'test/core_lang/test_s13rule1o_wb.jl:        "ERROR: Out of global-stack.\nERROR: No room for exception term.  Abo''rting.\n"'
    'test/core_lang/test_stack_limit.jl:        "\nERROR: Out of global-stack.\nERROR: No room for exception term.  Abo''rting.\n" *'
    'test/core_lang/test_s13rule1f_wb.jl:    @test _f1_call(db, "nb_setval(s13r1f, 0), prolog_listen(abo''rt, nb_setval(s13r1f, 1))")'
    'tools/mutants/S13RULE1I.py:         old="            PutString(\"abo''rt\\n\", out)                       # the echo of the key a\n",'
    'tools/mutants/S13RULE1I.py:         new="            PutString(\"abo''rt\\n\", out)\n            unblockSignal(sig)\n"),'
    'test/core_lang/test_s13keys_sset.out:t_close_on_abo''rt [instantiation_error,set_stream(stream,close_on_abo''rt(1)),set_stream(stream,close_on_abo''rt(on)),set_stream(stream,close_on_abo''rt(off)),set_stream(stream,close_on_abo''rt(true)),set_stream(stream,close_on_abo''rt(false))]-stream_property(stream,close_on_abo''rt(false))'
    'test/core_lang/test_s13keys_sset.pl:t_close_on_abo''rt(R) :- o([close_on_abo''rt(_), close_on_abo''rt(1), close_on_abo''rt(on), close_on_abo''rt(off), close_on_abo''rt(true), close_on_abo''rt(false)], close_on_abo''rt(_), R).'
    'test/core_lang/test_s13keys_sset.pl:      t_close_on_abo''rt, t_record_position, t_record_position_on, t_line_position, t_file_name, t_timeout, t_timeout_float, t_timeout_neg, t_timeout_big, t_tty, t_encoding,'
    'test/core_lang/test_s13rule1o_wb.jl:@testset "a ball without room is the atom abo''rt" begin'
    'tools/mutants/S13FIXD5.py:    dict(id="A1 the cells upstream refuses take the ball'\''s room (KILL a01, a02, a03: abo''rt)", file=AL,'
    'tools/mutants/S13RULE1O.py:    dict(id="S13RULE1O-R5 the ball is laid without room (KILL the abo''rt row)", file=AL, targets=[TW, OV, SO],'
    'test/core_lang/test_s13udp1104_swipl.jl:# `packages/clib/test_udp_sockets.pl` (restart_after_abo''rt) compares the id of the restarted proxy with the old one'\''s and failed so in CI.'
    'packages/xpce/src/sdl/sdldraw.jl:        "Drawing %d seg''ments with %s (pen=%.1f)\n", n, pp(colour), context.pen'
    'packages/xpce/test/test_sdlcamera.jl:    scan = [0xff, 0xda, 0x00, 0x02, 0xff, 0xc4, 0x00, 0x02, 0xff, 0xd9]    # what follows is no seg''ment'
    'packages/xpce/test/test_sdldraw.jl:            drawing(() -> X.r_3d_seg''ments(2, s, elevation(1), 0))'
    'packages/xpce/test/test_sdldraw.jl:        @test "Drawing %d seg''ments with %s (pen=%.1f)\n" in seen              # sdldraw.c:1587'
    'test/static_analysis_xpce.jl:_row(XP.abo''rtIsearchEditor, Tuple{XP.Editor, XP.BoolObj})'
    'test/static_analysis_xpce.jl:_row(XP.distance_seg''ment_point, Tuple{Float64, Float64, Float64, Float64, Float64, Float64})'
    'test/static_analysis_xpce.jl:_row(XP.getSeg''mentPath, Tuple{XP.Path, XP.Point, XP.PceInt})'
    'test/static_analysis_xpce.jl:_row(XP.r_3d_seg''ments, Tuple{Int, Vector{XP.iseg''ment}, XP.Elevation, Int})'
    'test/static_analysis_xpce.jl:_row(XP.seg''ment_radius, Tuple{XP.Menu})'
    'tools/mutants/S13XRD9.py:    m('\''D1'\'', "r_3d_seg''ments'\'' debug text says lines", '\''sdl/sdldraw.jl'\'', '\''Drawing %d seg''ments with'\'', '\''Drawing %d lines with'\'', TD),'
    'packages/xpce/src/ker/debug.jl:const SIG''SEGV = 11'
    'packages/xpce/src/ker/debug.jl:    elseif sig === SIG''SEGV'
    'packages/xpce/src/ker/debug.jl:    hostAction(HOST_SIGNAL, SIG''SEGV, handler)'
    'packages/xpce/src/ker/self.jl:    error("Seg''mentation violation")'
    'packages/xpce/src/unx/socket.jl:        (10053, "Software caused connection abo''rt"),          # WSAECONNABO''RTED'
    'packages/xpce/src/ker/declarations.jl:        "Line seg''ment"'
    'packages/xpce/test/test_socket.jl:@testset "the fault texts and rows (debug.c errorSignal, self.c cra''shPce, socket.c wsock_err_list)" begin'
    'packages/xpce/test/test_socket.jl:    @test X.hasSendMethodObject(X.GD.PCE, X.NAME_cra''sh)'
    'packages/xpce/test/test_socket.jl:    @test_throws ErrorException("Seg''mentation violation") X.cra''shPce(X.GD.PCE)'
    'packages/xpce/test/test_socket.jl:    @test SEEN == [(X.NAME_signal, "Seg''mentation violation"), (X.NAME_signal, "Floating point exception")]'
    'packages/xpce/test/test_socket.jl:    @test X.strName(X.GD.ClassLine.summary) == "Line seg''ment"'
    'packages/xpce/test/test_socket.jl:    @test rows == ["Software caused connection abo''rt"]'
    'tools/mutants/S13XLAST.py:    m('\''D1'\'', '\''signal 11 has no text'\'', D, '\''msg = "Seg''mentation violation"\n'\'', '\''msg = string(sig)\n'\'', TARGETS),'
    'tools/mutants/S13XLAST.py:    m('\''S1'\'', '\''the row has another selector'\'', S, '\''NAME_cra''sh, 0, nothing, cra''shPce,'\'', '\''NAME_fail, 0, nothing, cra''shPce,'\'', TARGETS),'
    'tools/mutants/S13XLAST.py:    m('\''S2'\'', '\''the method fails instead'\'', S, '\''error("Seg''mentation violation")'\'', '\''return FAIL'\'', TARGETS),'
    'tools/mutants/S13XLAST.py:    m('\''C1'\'', "class line has another summary", C, '\''"Line seg''ment"\n'\'', '\''"Line"\n'\'', TARGETS),'
    'packages/pengines/INDEX.pl:index(pengine_abo''rt(?), pengines, pengines).'
    'packages/stomp/INDEX.pl:index(stomp_abo''rt(?,?), stomp, stomp).'
    'test/library/test_s13index_swipl.out:INDEX.pl	path_seg''ments_atom/2 prolog_source prolog_source'
    'test/library/test_s13index_swipl.out:ext/pengines/INDEX.pl	pengine_abo''rt/1 pengines pengines'
    'test/library/test_s13index_swipl.out:ext/stomp/INDEX.pl	stomp_abo''rt/2 stomp stomp'
    'test/library/s13oddtop_gen.py:            "atom_chars(X, [a|_]).", "throw(time_limit_exceeded).", "throw(unwind(halt(3))).", "abo''rt.", "char_code(X, -1).",'
    'test/library/test_s13oddtop_3_swipl.in:|abo''rt.'
    'test/library/test_s13oddtop_5_swipl.out:trace-14	0	\ntrue.\n\nX = 2.\n\ndone\ntrue.\n\n\n	   Call: (13) p(_N) ? Trace commands:\n+                 set spy point         | -              clear spy point\n/c|e|r|f|u|a goal find goal at port     | .              repeat find\na                 abo''rt to toplevel     | A              alternatives\nb                 break (new toplevel)  | c (ret, space) creep to next port\n[depth] d         depth for printing    | e              exit Prolog\nf                 make goal fail        | [depth] g      backtrace (-N from top)\nh (?)             help                  | i              ignore current goal\nl                 leap to spy point     | L              list current goal\n[level] r         retry goal [at level] | s              skip over\n[level] S         save goal [at level]  | u              up (complete goal)\np                 print goals           | w              (quoted) write goals\nm                 exception details     | C              toggle show context\n   Call: (13) p(_N) ?    Call: (14) q(_N) ?    Exit: (14) q(1) ?    Call: (14) r(1) ?    Fail: (14) r(1) ?    Redo: (14) q(_N) ?    Exit: (14) q(2) ?    Call: (14) r(2) ?    Exit: (14) r(2) ?    Exit: (13) p(2) ? '
    'test/library/test_s13oddtop_5_swipl.out:trace-15	0	\ntrue.\n\nX = 2.\n\ndone\ntrue.\n\n\n	   Call: (13) p(_N) ? Trace commands:\n+                 set spy point         | -              clear spy point\n/c|e|r|f|u|a goal find goal at port     | .              repeat find\na                 abo''rt to toplevel     | A              alternatives\nb                 break (new toplevel)  | c (ret, space) creep to next port\n[depth] d         depth for printing    | e              exit Prolog\nf                 make goal fail        | [depth] g      backtrace (-N from top)\nh (?)             help                  | i              ignore current goal\nl                 leap to spy point     | L              list current goal\n[level] r         retry goal [at level] | s              skip over\n[level] S         save goal [at level]  | u              up (complete goal)\np                 print goals           | w              (quoted) write goals\nm                 exception details     | C              toggle show context\n   Call: (13) p(_N) ?    Call: (14) q(_N) ?    Exit: (14) q(1) ?    Call: (14) r(1) ?    Fail: (14) r(1) ?    Redo: (14) q(_N) ?    Exit: (14) q(2) ?    Call: (14) r(2) ?    Exit: (14) r(2) ?    Exit: (13) p(2) ? '
    'test/library/test_s13oddtop_7_swipl.out:325 unwind_message text(['\''Execution Abo''rted'\''],"ERROR: [Thread main] Execution Abo''rted\n")'
    'test/library/test_s13oddtop_7_swipl.out:648 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[foo]],"ERROR: [Thread main] Abo''rt: closed stream foo\n")'
    'test/library/test_s13oddtop_7_swipl.out:649 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[3]],"ERROR: [Thread main] Abo''rt: closed stream 3\n")'
    'test/library/test_s13oddtop_7_swipl.out:650 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[A]],"ERROR: [Thread main] Abo''rt: closed stream _N\n")'
    'test/library/test_s13oddtop_7_swipl.out:651 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[f(A,A,'\''B'\'')]],"ERROR: [Thread main] Abo''rt: closed stream f(_N,_N,'\''B'\'')\n")'
    'test/library/s13oddargs_preds.pl:pred(331,abo''rt,0).'
    'test/library/s13oddargs_rows.pl:skip(abo''rt, unwinds_the_program).'
    'test/core_lang/test_s13state_swipl.jl:            @test gd.halt_exited == [134]           # swipl: a fatal error, abo''rt()'
    'test/library/s13good2_data_17.pl:row((path_seg''ments_atom(P, '\''a/b/c'\''), true), P).'
    'test/library/s13good2_data_17.pl:row((path_seg''ments_atom(a/b/c, A)), A).'
    'test/library/s13good2_data_17.pl:row((path_seg''ments_atom(library(a/b), A)), A).'
    'test/library/test_s13good2_17_swipl.out:58 path_seg''ments_atom/2 sols([a/b/c-det],"")'
    'test/library/test_s13good2_17_swipl.out:59 path_seg''ments_atom/2 sols(['\''a/b/c'\''-det],"")'
    'test/library/test_s13good2_17_swipl.out:60 path_seg''ments_atom/2 ex(type_error(file_path,library(a/b)))'
    'packages/xpce/test/test_s13xrows_calls_2_swipl.out:c(path,call(g,seg''ment,ok))	path-g-seg''ment-ok-false'
    'packages/xpce/test/test_s13xrows_calls_2_swipl.out:c(path,call(g,seg''ment,few))	path-g-seg''ment-few-false'
    'packages/xpce/test/test_s13xrows_reflect_3_swipl.out:r(menu,classvar(seg''ment_background))	classvar(menu,seg''ment_background,type(colour),default(obj(string,ui_button_background)))'
    'packages/xpce/test/test_s13xrows_reflect_3_swipl.out:r(menu,classvar(seg''ment_border))	classvar(menu,seg''ment_border,type(colour),default(obj(string,ui_separator)))'
    'packages/xpce/test/test_s13xrows_reflect_3_swipl.out:r(menu,classvar(seg''ment_pressed))	classvar(menu,seg''ment_pressed,type(colour),default(obj(string,ui_button_pressed)))'
    'packages/xpce/test/test_s13xrows_reflect_4_swipl.out:r(path,get(seg''ment))	get(path,seg''ment,['\''point|event'\'','\''[0..]'\''],returns(point))'
    'packages/xpce/test/test_s13xrows_reflect_4_swipl.out:r(pce,send(cra''sh))	send(pce,cra''sh,[])'
    'packages/xpce/test/test_s13xrows_reflect_5_swipl.out:r(var,var('\''_global_value'\''))	var(var,'\''_global_value'\'',type(any),access(get),init(@(nil)),group(abo''rt))'
    'test/static_analysis_xpce.jl:_row(XP.cra''shPce, Tuple{XP.Pce})'
    'packages/protobufs/protobufs.pl:    exclude(unknown_field(MessageType), Seg''ments, KnownSeg''ments),'
    'packages/protobufs/protobufs.pl:    maplist(seg''ment_to_term(MessageType, MaxDepth), KnownSeg''ments, MsgFields),'
    'packages/protobufs/protobufs.pl:    wire_repeat(Declared, Type, Seg''ment, RepeatOptional),'
    'packages/protobufs/protobufs.pl:        exclude(unknown_field(ContextType), MsgSeg''ments, KnownSeg''ments),'
    'packages/protobufs/protobufs.pl:        maplist(seg''ment_to_term(ContextType, Depth1), KnownSeg''ments, MsgFields),'
    'packages/protobufs/protobufs.pl:unknown_field(_ContextType, _Seg''ment) :-'
    'packages/protobufs/protobufs.pl:unknown_field(ContextType, Seg''ment) :-'
    'packages/protobufs/protobufs.pl:    seg''ment_type_tag(Seg''ment, _, Tag),'
    'packages/protobufs/protobufs.pl:wire_repeat(norepeat, _Type, _Seg''ment, RepeatOptional) =>'
    'packages/protobufs/protobufs.pl:wire_repeat(Declared, Type, Seg''ment, RepeatOptional) =>'
    'packages/protobufs/protobufs.pl:    ;   seg''ment_type_tag(Seg''ment, length_delimited, _)'
    # S13PKGJ: packages/clib/form.jl:101, our own line
    'packages/clib/form.jl:        if e == p                                               # empty seg''ment: skip the &'
    # S13PKGJ: packages/clib/form.jl:91, our own line
    'packages/clib/form.jl:    # SYNC: packages-clib 1cdbe1c (after 11.1.3): the seg''ment ends at `&` first; an empty one is skipped, one without'
    # S13PKGJ: packages/clib/uri.jl:808, our own line
    'packages/clib/uri.jl:        value.stop == name.start && continue                    # empty seg''ment'
    # S13PKGJ: tools/mutants/S13PKGFIXC.py:25, our own line
    'tools/mutants/S13PKGFIXC.py:         old="        value.stop == name.start && continue                    # empty seg''ment\n",'
    # S13PKGJ: tools/mutants/S13PKGFIXP.py:86, our own line
    'tools/mutants/S13PKGFIXP.py:         new='\'':- else.\nunknown_field_x(ContextType, Seg''ment) :-\n'\''),'
    # S13PKGJ: tools/mutants/S13PKGFIXP.py:85, our own line
    'tools/mutants/S13PKGFIXP.py:         old='\'':- else.\nunknown_field(ContextType, Seg''ment) :-\n'\'','
    'packages/xpce/test/test_sdldraw.jl:        lit = drawing(() -> X.r_3d_seg''ments(2, s, elevation(1), 1))'
    'src/pl-read.jl:    # ORIGINAL: the locals of `complex_term` (upstream'\''s are on the C stack and its seg''mented stack), kept with the read data'
)
LSPEC_N=209
if [ "${#LSPEC[@]}" = "$LSPEC_N" ] && [ "${#D0164_PATH_LINES[@]}" = "$LSPEC_N" ] && [ "${D0164_PATH_LINES[*]}" = "${LSPEC[*]}" ]; then
    ok "LINE-list: the lines are the reviewed list ($LSPEC_N entries, in order)"
else bad "LINE-list: the lines differ from the reviewed list" "has ${#D0164_PATH_LINES[@]}, want $LSPEC_N"; fi
# linekind KIND PATH LINE — sets LP and LL, the path and the added line of one kind
linekind() {
    local t=""
    LP="$2" LL="$3"
    case "$1" in
    t) ;;
    g) shopt -s nocasematch; [[ "$3" =~ $TERMS164 ]] && t="${BASH_REMATCH[0]}"; shopt -u nocasematch; LL="${3/"$t"/my${t}Longer}" ;;
    w) LL="$3  # the $ABO of a $SEGM" ;;
    p) LP="src/other.jl" ;;
    q) LP="x/$2" ;;
    i) LL=" $3" ;;
    e) LL="$3 " ;;
    m) LL="$3; $3" ;;
    esac
}
# lineread KIND — SEEN: the added lines the scan reads, SEEN_N their number, SEEN_H how many of them are hits after the filter
declare -A SEEN
lineread() {
    local e l d="" out
    for e in "${LSPEC[@]}"; do
        linekind "$1" "${e%%:*}" "${e#*:}"
        d+="diff --git a/$LP b/$LP"$'\n'"--- a/$LP"$'\n'"+++ b/$LP"$'\n'"@@ -0,0 +1 @@"$'\n'"+$LL"$'\n'
    done
    out="$(printf '%s' "$d" | d0164_added 2> /dev/null)"
    SEEN=() SEEN_N=0
    while IFS= read -r l; do [ -z "$l" ] || { SEEN["$l"]=1; SEEN_N=$((SEEN_N + 1)); }; done <<< "$out"
    SEEN_H="$(printf '%s\n' "$out" | d0164_filter | grep -iE "$TERMS164" | grep -vcF "${D0164_JOINED_MARK%% *}")"
}
# HOLDS: the entries whose own line holds a strong term
declare -A HOLDS
while IFS=: read -r n _; do HOLDS[$((n - 1))]=1; done < <(printf '%s\n' "${LSPEC[@]#*:}" | grep -niE "$TERMS164")
lineread t
for i in "${!LSPEC[@]}"; do
    e="${LSPEC[$i]}"; linekind t "${e%%:*}" "${e#*:}"
    if [ -z "${HOLDS[$i]:-}" ]; then bad "LINE-t$((i + 1)): the line holds no strong term: $e"
    elif [ -n "${SEEN["+$LL"]:-}" ]; then bad "LINE-t$((i + 1)): the line is read in its own file: $e"
    else ok "LINE-t$((i + 1)): the line passes in its own file: $e"; fi
done
[ "$SEEN_N" = 0 ] && ok "LINE-t: nothing else of that diff is read" || bad "LINE-t: $SEEN_N lines are read"
for k in "g:the term glued into a longer name" "w:an unlisted word beside it" "p:in another file" "q:below a longer path that ends in its own" \
    "i:one blank more before it" "e:one blank more after it" "m:the line twice on one line"; do
    lineread "${k%%:*}"
    for i in "${!LSPEC[@]}"; do
        e="${LSPEC[$i]}"; linekind "${k%%:*}" "${e%%:*}" "${e#*:}"
        [ -n "${SEEN["+$LL"]:-}" ] && ok "LINE-${k%%:*}$((i + 1)): refused, ${k#*:}: $e" || bad "LINE-${k%%:*}$((i + 1)): NOT refused, ${k#*:}: $e"
    done
    [ "$SEEN_N $SEEN_H" = "$LSPEC_N $LSPEC_N" ] && ok "LINE-${k%%:*}: all $LSPEC_N lines are read, and each one is a hit" || bad "LINE-${k%%:*}: $SEEN_N lines are read, $SEEN_H hits, want $LSPEC_N"
done
# near misses: a sibling of a listed text, and the ways past the key
line_refused() { mkdiff "$2" "$3" | dhits > /dev/null && ok "$1" || bad "$1: NOT refused"; }
TM=packages/xpce/src/txt/terminal_5.jl SF=packages/xpce/src/ker/self.jl
line_refused "LINE-v1: the short line with another number" $TM "            $SEGM = 1"
line_refused "LINE-v2: the short line without its indent" $TM "$SEGM = 0"
line_refused "LINE-v3: a listed line of one file in another listed file" $SF "            $SEGM = 0"
line_refused "LINE-v4: the bare word in a listed file" $SF "$CRA"
line_refused "LINE-v5: the function with another argument type" $SF "@pce function ${CRA}Pce(pce::PceAny)::status"
line_refused "LINE-v6: the class row with another arity" $SF "        NAME_$CRA, 1, nothing, ${CRA}Pce,"
line_refused "LINE-v7: another message of that function" packages/xpce/src/ker/debug.jl "        msg = \"Seg""mentation fault\""
line_refused "LINE-v8: a listed line as a comment" $TM "#            $SEGM = 0"
line_refused "LINE-v9: the path alone, with another line of the file" src/pl-ext.jl "# the $ABO"
line_refused "LINE-v10: a carriage return at its end" $TM "            $SEGM = 0"$'\r'
line_refused "LINE-v11: a listed line in joined pieces" $SF 'x = "cra" * "sh"'
{ mkdiff $TM "x = 1"; mkdiff src/a.jl "            $SEGM = 0"; } | dhits > /dev/null && ok "LINE-v12: the path ends with its file" || bad "LINE-v12: the path of the file before counts"
mkdiff src/a.jl "++ b/$TM" "            $SEGM = 0" | dhits > /dev/null && ok "LINE-v13: an added line that looks like a header gives no path" || bad "LINE-v13: a content line spoofs the path"
{ mkdiff $TM "            $SEGM = 0"; printf '+the %s\n' "$ABO"; } | dhits > /dev/null && ok "LINE-v14: the line after a listed one is read" || bad "LINE-v14: the line after a listed one is not read"
refused "LINE-v15: a listed line without a path (a commit message)" "            $SEGM = 0"
o="$(mkdiff $TM "            $SEGM = 0" | d0164_added 2>&1 > /dev/null)"
case "$o" in *"1 line(s) not read"*) ok "LINE-v16: the number of lines let through is said";; *) bad "LINE-v16: lines are let through without a word" "$o";; esac

# the one file outside packages/ that passes by path and blob id (rows "BLOB-*"); the text is hand-made: the diff's id decides
BLOB=160b372174aff17a9a7a0bae98f5d3357097ed65 BLOBP=vendor/swipl-devel/library/sandbox.pl
blobdiff() { printf 'diff --git a/%s b/%s\nindex %s..%s 100644\n--- a/%s\n+++ b/%s\n@@ -0,0 +1 @@\n+the %s\n' "$2" "$2" 0000000000000000000000000000000000000000 "$1" "$2" "$2" "$ABO"; }
[ "${D0164_BLOBS[*]}" = "$BLOB $BLOBP" ] && ok "BLOB-list: one file, the reviewed one" || bad "BLOB-list: the files differ from the reviewed list" "${D0164_BLOBS[*]}"
blobdiff "$BLOB" "$BLOBP" | dhits > /dev/null && bad "BLOB-t: the file is read" || ok "BLOB-t: the file passes at its path with its blob id"
blobdiff "${BLOB%2}3" "$BLOBP" | dhits > /dev/null && ok "BLOB-v1: with another blob id it is read" || bad "BLOB-v1: another blob id passes"
blobdiff "$BLOB" vendor/swipl-devel/library/sandbox2.pl | dhits > /dev/null && ok "BLOB-v2: at another path it is read" || bad "BLOB-v2: another path passes"
blobdiff "$BLOB" library/sandbox.pl | dhits > /dev/null && ok "BLOB-v3: at upstream's path it is read" || bad "BLOB-v3: upstream's path passes"
blobdiff "${BLOB:0:12}" "$BLOBP" | dhits > /dev/null && ok "BLOB-v4: with an abbreviated blob id it is read" || bad "BLOB-v4: an abbreviated blob id passes"

# --- D-1671 item 3 (2026-12-24): a file that is upstream's own, by path AND blob id (rows "UP-*") ------------------------
# A scratch repository with real files, read with the call sites' own `git diff --full-index`; the list is a fixture (the
# real one is checked below), its SHA-256 and the pin are set as dterm.sh sets them.
UPR="$SCRATCH/up"; UPL="$SCRATCH/uplist"; mkdir -p "$UPR" "$UPL"
upg() { git -C "$UPR" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
PINX=1111111111111111111111111111111111111111
upg init -q . && upg commit -q --allow-empty -m base
UPBASE="$(upg rev-parse HEAD)"
UPTEXT="% upstream's comment: the $ABO of a goal
w :- x('ab' 'ort').
y."
A=packages/p/a.pl; B=packages/p/b.pl; M=packages/p/here/m.pl
printf '%s\n' "$UPTEXT" > "$UPL/a"; printf '%s\n%% b\n' "$UPTEXT" > "$UPL/b"; printf '%s\n%% m\n' "$UPTEXT" > "$UPL/m"
BA="$(git hash-object --no-filters "$UPL/a")"; BB="$(git hash-object --no-filters "$UPL/b")"; BM="$(git hash-object --no-filters "$UPL/m")"
uplist() {  # uplist NAME [HEADER-COMMIT [EXTRA-LINE]] — a well-formed list with an optional extra line
    { echo "# SWI-Prolog/swipl-devel ${2:-$PINX} — fixture"; printf '100644 blob %s\t%s\n' "$BA" "$A" "$BB" "$B"; printf '100644 blob %s\t%s\t%s\n' "$BM" packages/p/m.pl "$M"; [ -z "${3:-}" ] || printf '%s\n' "$3"; } > "$UPL/$1"
}
upsha() { sha256sum < "$1" | cut -d' ' -f1; }
uplist good; echo "commit: $PINX" > "$UPL/PINFILE"
# upcommit PATH FILE [PATH FILE]... — one commit on UPBASE that adds the files
upcommit() {
    upg checkout -q --detach "$UPBASE"
    while [ $# -gt 0 ]; do mkdir -p "$UPR/$(dirname "$1")"; cp "$2" "$UPR/$1"; upg add -- "$1"; shift 2; done
    upg commit -q -m files
}
# REAL=1: the list, its pin and its SHA-256 are those of the tools/ under test, not the fixture's
uphits() { [ -n "${REAL:-}" ] || { D0164_LIST="${L:-$UPL/good}"; D0164_PIN="$UPL/PINFILE"; D0164_LIST_SHA256="$PINX ${H:-$(upsha "$D0164_LIST" 2> /dev/null)}"; }; d0164_added 2> /dev/null | d0164_filter | grep -iE "$TERMS164"; }
updiff() { upg diff "${@:---full-index}" "$UPBASE" HEAD; }
up_refused() { if (updiff | uphits) > /dev/null; then ok "$1"; else bad "$1: NOT refused"; fi; }
up_passes() {  # the raw added lines must hold a term, or the row proves nothing
    if ! updiff | grep '^+' | grep -iE "$TERMS164" > /dev/null; then bad "$1: the row is vacuous"  # no -q: under pipefail a large diff would fail
    elif h="$(updiff | uphits)"; then bad "$1" "still a hit: $h"; else ok "$1"; fi
}
upcommit "$A" "$UPL/a"
up_passes "UP-a1: an allowed file passes (its path and its blob id are one entry)"
L="$UPL/none" H="$(upsha "$UPL/good")" up_refused "UP-l1: the same file with the list missing"
mkdir -p "$UPL/dir"; L="$UPL/dir" H="$(upsha "$UPL/good")" up_refused "UP-l2: with a list that cannot be read"
{ cat "$UPL/good"; echo "# x"; } > "$UPL/grown"; L="$UPL/grown" H="$(upsha "$UPL/good")" up_refused "UP-l3: with a list that is not the reviewed one (SHA-256)"
L="$UPL/grown" up_passes "UP-l3b: the same list under its own SHA-256 (the row above is the SHA-256)"
uplist otherpin 2222222222222222222222222222222222222222; L="$UPL/otherpin" up_refused "UP-l4: with a list of another commit than the pin"
uplist junk "$PINX" "packages/p/c.pl"; L="$UPL/junk" up_refused "UP-l5: with a list that holds a malformed line"
uplist twice "$PINX" "$(printf '100644 blob %s\t%s' "$BB" "$A")"; L="$UPL/twice" up_refused "UP-l6: with a list that names a path twice"
uplist outside "$PINX" "$(printf '100644 blob %s\t%s' "$BB" src/x.jl)"; L="$UPL/outside" up_refused "UP-l7: with a list that names a path outside packages/"
: > "$UPL/empty"; L="$UPL/empty" up_refused "UP-l8: with an empty list"
if (updiff --abbrev=12 | uphits) > /dev/null; then ok "UP-d1: an abbreviated blob id matches nothing"; else bad "UP-d1: an abbreviated blob id is matched"; fi
o="$(updiff | (PATH="$BIN_REAL"; D0164_LIST="$UPL/good" D0164_PIN="$UPL/PINFILE" D0164_LIST_SHA256="$PINX $(PATH=/usr/bin:/bin upsha "$UPL/good")"; d0164_added 2> /dev/null | d0164_filter | grep -iE "$TERMS164"))"
[ -n "$o" ] && ok "UP-l9: without sha256sum the list is not used" || bad "UP-l9: the list is used unchecked"
sed '1s/upstream/Upstream/' "$UPL/a" > "$UPL/a1"
[ "$(cmp -l "$UPL/a" "$UPL/a1" | wc -l)" = 1 ] && ok "UP-b0: the changed copy differs in exactly one byte" || bad "UP-b0: the changed copy does not differ in one byte"
upcommit "$A" "$UPL/a1"; up_refused "UP-b1: a copy of an allowed file with one byte changed"
upcommit packages/p/c.pl "$UPL/a"; up_refused "UP-b2: an allowed blob at a path that is not listed"
upcommit "$B" "$UPL/a"; up_refused "UP-b3: an allowed blob at another entry's path"
upcommit "$M" "$UPL/m"; up_passes "UP-b4: a listed file that lies at another path here than upstream's passes at that path"
# a row with a second path: (blob id, path here) and nothing else (audit D-1674 item 1)
upcommit packages/p/here/other.pl "$UPL/m"; up_refused "UP-m2: the blob of a moved row at a path that is not listed"
upcommit packages/p/m.pl "$UPL/m"; up_refused "UP-m3: the blob of a moved row at upstream's path of that row"
uplist both "$PINX" "$(printf '100644 blob %s\t%s' "$BM" packages/p/m.pl)"
upcommit packages/p/m.pl "$UPL/m" "$M" "$UPL/m"; L="$UPL/both" up_passes "UP-m3b: upstream's path passes when it has a row of its own, beside the moved one"
sed '1s/upstream/Upstream/' "$UPL/m" > "$UPL/m1"
upcommit "$M" "$UPL/m1"; up_refused "UP-m4: a moved file with one byte changed"
# a second path that is malformed or named twice: the list gives no exemption at all, so not to its good row for $A either
upcommit "$A" "$UPL/a"
upbad() {  # upbad ROW-NAME EXTRA-LINE
    uplist bad2 "$PINX" "$2"; L="$UPL/bad2" up_refused "$1"
}
upbad "UP-m5a: a list whose second path lies outside packages/" "$(printf '100644 blob %s\t%s\t%s' "$BB" packages/p/u.pl src/x.jl)"
upbad "UP-m5b: a list whose second path is empty" "$(printf '100644 blob %s\t%s\t' "$BB" packages/p/u.pl)"
upbad "UP-m5c: a list with a line of two second paths" "$(printf '100644 blob %s\t%s\t%s\t%s' "$BB" packages/p/u.pl packages/p/v.pl packages/p/w.pl)"
upbad "UP-m5d: a list with two rows of the same second path" "$(printf '100644 blob %s\t%s\t%s' "$BB" packages/p/u.pl "$M")"
upbad "UP-m5e: a list whose second path another row holds" "$(printf '100644 blob %s\t%s\t%s' "$BB" packages/p/u.pl "$A")"
upbad "UP-m5f: a list whose first path is a moved row's second path" "$(printf '100644 blob %s\t%s' "$BB" "$M")"
uplist ctl "$PINX" "$(printf '100644 blob %s\t%s\t%s' "$BB" packages/p/u.pl packages/p/v.pl)"
L="$UPL/ctl" up_passes "UP-m5g: with a well-formed second path in that place the good row counts (the control of UP-m5a..f)"
upcommit "x/$A" "$UPL/a"; up_refused "UP-b5: an allowed blob below a longer path that ends in a listed one"
upcommit "$A" "$UPL/a" packages/p/z.pl "$UPL/a1"; up_refused "UP-b6: the exemption ends with its file"
upcommit "$A" "$UPL/a" "$B" "$UPL/b"; up_passes "UP-a2: two allowed files pass"
{ echo "++ b/packages/p/s.pl"; echo "the $ABO"; } > "$UPL/spoof"
uplist sp "$PINX" "$(printf '100644 blob %s\t%s' "$(git hash-object --no-filters "$UPL/spoof")" packages/p/s.pl)"
upcommit packages/p/s.pl "$UPL/spoof"; L="$UPL/sp" up_passes "UP-b7a: a file that quotes its own listed path passes at that path"
upcommit packages/p/other.pl "$UPL/spoof"; L="$UPL/sp" up_refused "UP-b7: at another path, the content that looks like the header of its listed path exempts nothing"
printf 'f(x) = x\n' > "$UPL/plain"; upcommit src/f.jl "$UPL/plain"
if (updiff | uphits) > /dev/null; then bad "UP-c1: a file with no hit is refused"; else ok "UP-c1: a file with no hit passes"; fi
# a rename onto the listed path: the diff has rename lines, and the new side is the allowed blob
UPOLD="$UPBASE"; for i in 1 2 3 4 5 6 7 8 9; do echo "line $i of a long file"; done > "$UPL/long"; { cat "$UPL/long"; printf '%s\n' "$UPTEXT"; } > "$UPL/longb"
upcommit packages/p/old.pl "$UPL/long"; UPBASE="$(upg rev-parse HEAD)"
upg mv packages/p/old.pl packages/p/r.pl; cp "$UPL/longb" "$UPR/packages/p/r.pl"; upg add -A; upg commit -q -m renamed
uplist ren "$PINX" "$(printf '100644 blob %s\t%s' "$(git hash-object --no-filters "$UPL/longb")" packages/p/r.pl)"
updiff --full-index -M | grep -q '^rename to' && ok "UP-r0: the fixture is a rename" || bad "UP-r0: the fixture is no rename"
if (updiff --full-index -M | L="$UPL/ren" uphits) > /dev/null; then ok "UP-r1: a renamed file is read, although path and blob id are listed"; else bad "UP-r1: a renamed file is not read"; fi
UPBASE="$UPOLD"
# a section that says binary is never matched (the text after it is hand-made: git prints no hunk there)
if { printf 'diff --git a/%s b/%s\nindex %s..%s 100644\nBinary files a/x and b/x differ\n+++ b/%s\n@@ -0,0 +1 @@\n+the %s\n' "$A" "$A" "$BB" "$BA" "$A" "$ABO"; } | uphits > /dev/null; then ok "UP-r2: a binary section is not matched"; else bad "UP-r2: a binary section is matched"; fi
if { printf 'diff --cc %s\nindex %s..%s\n--- a/%s\n+++ b/%s\n@@ -0,0 +1 @@\n+the %s\n' "$A" "$BB" "$BA" "$A" "$A" "$ABO"; } | uphits > /dev/null; then ok "UP-r3: a combined diff is not matched"; else bad "UP-r3: a combined diff is matched"; fi
# the reader itself: a diff that never reaches the awk refuses
o="$(updiff | (cat() { return 1; }; d0164_added 2> /dev/null))"
case "$o" in *"filter unavailable"*) ok "UP-f1: a diff that cannot be read refuses";; *) bad "UP-f1: a diff that cannot be read passes";; esac
# where the pin is read, and which list counts under it (rows "UP-p*"): a copy of dterm.sh in a tree of its own
UPT="$SCRATCH/uptree"; mkdir -p "$UPT/tools/githooks" "$UPT/vendor/swipl-devel"
cp "$TOOLS/githooks/dterm.sh" "$UPT/tools/githooks/"; cp "$UPL/good" "$UPT/tools/package_blobs.txt"
PINY=2222222222222222222222222222222222222222
# upentries SUMS — how many entries the copy's list gives when SUMS is the reviewed text
upentries() { bash -c '. "$1"; D0164_LIST_SHA256="$2"; d0164_upstream 2> /dev/null | wc -l' _ "$UPT/tools/githooks/dterm.sh" "$1"; }
uprow() { [ "$2" = "$3" ] && ok "$1" || bad "$1" "$3 entries, want $2"; }
G="$(upsha "$UPL/good")"
echo "commit: $PINX" > "$UPT/vendor/swipl-devel/PIN"; echo "commit: $PINY" > "$UPT/tools/SWIPL_VERSION"
uprow "UP-p1: the pin is the one of vendor/swipl-devel/PIN, whatever tools/SWIPL_VERSION says" 3 "$(upentries "$PINX $G")"
uprow "UP-p2: the list under another pin's line only" 0 "$(upentries "$PINY $G")"
uprow "UP-p3: the second line of the reviewed text counts as the first does" 3 "$(upentries "$PINY ${G%?}x"$'\n'"$PINX $G")"
uprow "UP-p4: the pin of one line with the list of another" 0 "$(upentries "$PINX ${G%?}x"$'\n'"$PINY $G")"
uprow "UP-p5: a part of the SHA-256" 0 "$(upentries "$PINX ${G%?}")"
uprow "UP-p6: no reviewed list" 0 "$(upentries "")"
echo "commit: $PINY" > "$UPT/vendor/swipl-devel/PIN"; echo "commit: $PINX" > "$UPT/tools/SWIPL_VERSION"
uprow "UP-p7: a pin the list does not name, although tools/SWIPL_VERSION names it" 0 "$(upentries "$PINX $G"$'\n'"$PINY $G")"
echo "no commit" > "$UPT/vendor/swipl-devel/PIN"
uprow "UP-p8: a pin file without a commit is not passed over" 0 "$(upentries "$PINX $G")"
rm "$UPT/vendor/swipl-devel/PIN"
uprow "UP-p9: in a tree without vendor/swipl-devel/PIN the pin is tools/SWIPL_VERSION's" 3 "$(upentries "$PINX $G")"
[ "$(. "$TOOLS/githooks/dterm.sh"; printf '%s' "$D0164_LIST_SHA256" | sha256sum | cut -c1-16)" = cafc7b90792a257a ] && ok "UP-p10: the reviewed lists are these five" || bad "UP-p10: the reviewed lists are others"

# the two moved files of the real list (audit D-1674 item 1), read with the real list; the files are this repository's
REPO="$(cd "$(dirname "$0")/.." && pwd)"
for pair in packages/pengines/http/web/js/pengines.js:packages/pengines/web/js/pengines.js packages/swipy/janus.pl:packages/swipy/janus/janus.pl; do
    here="${pair%:*}"; theirs="${pair#*:}"; n="${here##*/}"
    upcommit "$here" "$REPO/$here"; REAL=1 up_passes "UP-n1: $n is let through at its path here"
    upcommit "${here%/*}/copy-$n" "$REPO/$here"; REAL=1 up_refused "UP-n2: $n's blob at another path"
    upcommit "$theirs" "$REPO/$here"; REAL=1 up_refused "UP-n3: $n's blob at upstream's path, which has no row of its own"
    sed '1s/./#/' "$REPO/$here" > "$UPL/n1"
    [ "$(cmp -l "$REPO/$here" "$UPL/n1" | wc -l)" = 1 ] && ok "UP-n4a: the changed $n differs in exactly one byte" || bad "UP-n4a: the changed $n does not differ in one byte"
    upcommit "$here" "$UPL/n1"; REAL=1 up_refused "UP-n4: $n with one byte changed"
done
# the real list, in the tools/ under test: it is the reviewed one, and it is upstream's tree
n="$(d0164_upstream 2> /dev/null | wc -l)"
[ "$n" -gt 0 ] && [ "$n" = "$(grep -vc '^#' "$TOOLS/package_blobs.txt")" ] && ok "UP-t1: tools/package_blobs.txt is the reviewed list ($n entries)" || bad "UP-t1: tools/package_blobs.txt gives $n entries"
for f in "githooks/pre-push" "prepush.sh" "land_check.sh" "verdict_read.py"; do
    [ "$(grep -cE 'diff(", "| )--full-index' "$TOOLS/$f")" = 1 ] && ok "UP-t2: $f gives the scan full blob ids" || bad "UP-t2: $f does not give the scan full blob ids"
done
if [ -n "${LOGICKERNEL_UPSTREAM_SWIPL_DEVEL:-}" ] || [ -e "$HOME/dev-zone/swipl-devel/.git" ]; then
    o="$("$TOOLS/vendor_packages.sh" check 2>&1)" && ok "UP-t3: $o" || bad "UP-t3: the list is not upstream's tree" "$o"
else
    echo "  NOTE no swipl-devel checkout: the list was NOT compared with upstream's tree here (test/test_vendored_packages.jl does it in CI)"
fi

# --- D-1697 item 1 (2026-12-25): upstream's own test files at the pinned commit, unchanged (rows "UT-*") -----------------
# tools/swipl_test_blobs.txt, the second list: the same reader, a SHA-256 and a pin (vendor/swipl-devel/PIN) of its own. THE GUARD:
# its entries are exactly the files under vendor/swipl-devel/tests whose text the scan would refuse, each with the blob id it has there.
UTL="$SCRATCH/utlist"; mkdir -p "$UTL"
UTPIN="$(sed -n 's/^commit: //p' "$REPO/vendor/swipl-devel/PIN")"
# ut_entries LIST SHA256 — the ONE extractor, for both sides: dterm.sh's own reader of a list, in byte order
ut_entries() { (D0164_TESTS_LIST="$1"; D0164_TESTS_LIST_SHA256="$2"; d0164_upstream_tests 2> /dev/null) | LC_ALL=C sort; }
# the other side, in the list's own form: what lies there and holds a term outside every allowlisted token
{
    echo "# SWI-Prolog/swipl-devel $UTPIN — made from the vendored files"
    grep -rliE "$TERMS164" "$REPO/vendor/swipl-devel/tests" | LC_ALL=C sort | while IFS= read -r f; do
        d0164_filter < "$f" | grep -iE "$TERMS164" > /dev/null || continue
        p="${f#"$REPO/vendor/swipl-devel/"}"
        printf '100644 blob %s\t%s\t%s\n' "$(git hash-object --no-filters "$f")" "$p" "vendor/swipl-devel/$p"
    done
} > "$UTL/there"
UTREAL="$TOOLS/swipl_test_blobs.txt"
# ut_guard LIST SHA256 — both sides non-empty and equal
ut_guard() {
    local a b
    a="$(ut_entries "$1" "$2")"; b="$(ut_entries "$UTL/there" "$(upsha "$UTL/there")")"
    [ -n "$a" ] && [ -n "$b" ] && [ "$a" = "$b" ]
}
ut_count() { ut_entries "$1" "$(upsha "$1")" | grep -c .; }
UTN="$(grep -vc '^#' "$UTREAL")"
ut_guard "$UTREAL" "$D0164_TESTS_LIST_SHA256" && ok "UT-g1: the reviewed list is the vendored test files that hold a term ($UTN entries)" ||
    bad "UT-g1: tools/swipl_test_blobs.txt is not the vendored test files that hold a term" "$(diff <(ut_entries "$UTREAL" "$D0164_TESTS_LIST_SHA256") <(ut_entries "$UTL/there" "$(upsha "$UTL/there")"))"
# each altered list has its own SHA-256 here, and as many entries as it should: what fails is the comparison, not the reading
ut_fails() {  # ut_fails ROW LIST COUNT
    if cmp -s "$2" "$UTREAL"; then bad "$1: the list was not altered"
    elif [ "$(ut_count "$2")" != "$3" ]; then bad "$1: the altered list gives $(ut_count "$2") entries, not $3"
    elif ut_guard "$2" "$(upsha "$2")"; then bad "$1: the guard passes"
    else ok "$1"; fi
}
awk -F'\t' '!d && /^1/ { c = substr($1, 13, 1); $1 = substr($1, 1, 12) (c == "0" ? "1" : "0") substr($1, 14); d = 1 } { print }' OFS='\t' "$UTREAL" > "$UTL/altered"
ut_fails "UT-g2: the guard fails when one blob id is altered" "$UTL/altered" "$UTN"
UTX=tests/GC/test_gc_generational.pl
{ cat "$UTREAL"; printf '100644 blob %s\t%s\t%s\n' "$(git hash-object --no-filters "$REPO/vendor/swipl-devel/$UTX")" "$UTX" "vendor/swipl-devel/$UTX"; } > "$UTL/added"
ut_fails "UT-g3: the guard fails when one path is added (a vendored file that needs no entry, with its own blob id)" "$UTL/added" "$((UTN + 1))"
sed '$d' "$UTREAL" > "$UTL/dropped"
ut_fails "UT-g4: the guard fails when one entry is dropped" "$UTL/dropped" "$((UTN - 1))"
for v in altered added dropped; do
    ut_guard "$UTL/$v" "$D0164_TESTS_LIST_SHA256" && bad "UT-g5: the $v list counts under the reviewed SHA-256" || ok "UT-g5: the $v list gives nothing under the reviewed SHA-256"
done
# the scan itself, with the real list: each listed file, and what is not (path, blob id) of an entry
while IFS="$(printf '\t')" read -r _ here; do
    upcommit "$here" "$REPO/$here"; REAL=1 up_passes "UT-a1: ${here##*/} is let through at its path here"
done < <(ut_entries "$UTREAL" "$D0164_TESTS_LIST_SHA256")
UTF=vendor/swipl-devel/tests/core_text/test_write.pl
upcommit "$UTF" "$REPO/$UTF"
(D0164_TESTS_LIST="$UTL/none"; updiff | REAL=1 uphits) > /dev/null && ok "UT-b1: without the list the same file is read" || bad "UT-b1: without the list the same file passes"
sed "s/$UTPIN/2222222222222222222222222222222222222222/" "$UTREAL" > "$UTL/otherpin"
(D0164_TESTS_LIST="$UTL/otherpin"; D0164_TESTS_LIST_SHA256="$(upsha "$UTL/otherpin")"; updiff | REAL=1 uphits) > /dev/null && ok "UT-b2: with a list of another commit than vendor/swipl-devel/PIN the file is read" || bad "UT-b2: a list of another commit is used"
(D0164_LIST="$UTL/none"; updiff | REAL=1 uphits) > /dev/null && bad "UT-b3: a packages' list that cannot be read voids the test files' list" || ok "UT-b3: the test files' list stands without the packages' list"
# the packages' pin does not bear on the test files' list: that list is read under its own
printf 'commit: %040d\n' 2 > "$UTL/pkgpin"
(D0164_PIN="$UTL/pkgpin"; updiff | REAL=1 uphits) > /dev/null && bad "UT-b8: under another packages' pin the test files' list is not read" || ok "UT-b8: the test files' list is read under its own pin"
upcommit "$UTF" "$UPL/a"; REAL=1 up_refused "UT-b4: another file's text at a listed path"
sed '1s/./#/' "$REPO/$UTF" > "$UTL/n1"
[ "$(cmp -l "$REPO/$UTF" "$UTL/n1" | wc -l)" = 1 ] && ok "UT-b5a: the changed copy differs in exactly one byte" || bad "UT-b5a: the changed copy does not differ in one byte"
upcommit "$UTF" "$UTL/n1"; REAL=1 up_refused "UT-b5: a listed file with one byte changed is read"
upcommit "${UTF%/*}/copy.pl" "$REPO/$UTF"; REAL=1 up_refused "UT-b6: a listed blob at another path beside it"
upcommit "${UTF#vendor/swipl-devel/}" "$REPO/$UTF"; REAL=1 up_refused "UT-b7: a listed blob at upstream's path"
if [ -n "${LOGICKERNEL_UPSTREAM_SWIPL_DEVEL:-}" ] || [ -e "$HOME/dev-zone/swipl-devel/.git" ]; then
    o="$("$TOOLS/vendor_swipl.sh" scan-check 2>&1)" && ok "UT-t1: $o" || bad "UT-t1: the test files' list is not upstream's tree" "$o"
else
    echo "  NOTE no swipl-devel checkout: tools/swipl_test_blobs.txt was NOT compared with upstream's tree here"
fi

# --- D-1699 item 1: the name of an upstream test file, keyed on its path and blob id (rows "RD-*") -----------------------
# ONE extractor for both sides, `<blob id> <upstream path> <name>`: the entries of D0164_NAMED, and the vendored test files whose
# base name the plain grep matches, outside D0164_ALLOW, with the blob id they have there.
rd_rows() { LC_ALL=C awk -F'\t' 'NF == 3 { print $1 " " $2 " " $3 }' | LC_ALL=C sort; }
rd_entries() { printf '%s\n' "$@" | rd_rows; }
rd_there() {
    (cd "$REPO/vendor/swipl-devel" && find tests -type f | LC_ALL=C sort | while IFS= read -r p; do
        b="${p##*/}"
        printf '%s\n' "$b" | (D0164_TESTS_LIST="$UTL/none"; d0164_filter 2> /dev/null) | grep -iE "$TERMS164" > /dev/null || continue
        printf '%s\t%s\t%s\n' "$(git hash-object --no-filters "$p")" "$p" "$b"
    done) | rd_rows
}
rd_guard() { local a b; a="$(rd_entries "$@")"; b="$(rd_there)"; [ -n "$a" ] && [ -n "$b" ] && [ "$a" = "$b" ]; }
RDN=${#D0164_NAMED[@]}
rd_guard "${D0164_NAMED[@]}" && ok "RD-g1: the named entries are the vendored test files whose name holds a term ($RDN)" ||
    bad "RD-g1: D0164_NAMED is not the vendored test files whose name holds a term" "$(diff <(rd_entries "${D0164_NAMED[@]}") <(rd_there))"
IFS="$(printf '\t')" read -r rdb rdp rdt <<< "${D0164_NAMED[0]}"
rdx="$([ "${rdb:0:1}" = 0 ] && echo 1 || echo 0)${rdb:1}"
RDALT="$rdx$(printf '\t')$rdp$(printf '\t')$rdt"
[ "$(rd_entries "$RDALT" | grep -c .)" = 1 ] && ! rd_guard "$RDALT" && ok "RD-g2: the guard fails when the blob id is altered" || bad "RD-g2: the guard passes with an altered blob id"
allowed "RD-t1: the name as a call writes it" "    up_run_test_file(_UPT, \"debug\", \"$rdt\")"
allowed "RD-t2: the name in a manifest row" "100644 blob $rdb	$rdp"
refused "RD-v1: the name glued into a longer name" "my_$rdt"
refused "RD-v2: the name without its extension" "${rdt%.pl}"
refused "RD-v3: the word beside the name" "$rdt and $ABO"
(D0164_NAMED=("$RDALT"); hits "$rdt") > /dev/null 2>&1 && ok "RD-b1: with an altered blob id the name is refused" || bad "RD-b1: the name passes with an altered blob id"
(D0164_NAMED=("$rdb$(printf '\t')tests/debug/other.pl$(printf '\t')$rdt"); hits "$rdt") > /dev/null 2>&1 && ok "RD-b2: with another path the name is refused" || bad "RD-b2: the name passes with another path"
(D0164_TESTS_LIST="$UTL/none"; hits "$rdt") > /dev/null 2>&1 && ok "RD-b3: without the reviewed list the name is refused" || bad "RD-b3: the name passes without the list"

# --- D-1699 item 2: keyed lines of our own files (rows "LN-*") ------------------------------------------------------------
# ONE extractor for both sides, `<blob id> <path> <line>`: the entries of D0164_LINES, and the lines of the ruled file that
# the filter refuses, with the blob id the file has here.
LNF=packages/clib/nonblockio-win.jl
ln_rows() { LC_ALL=C awk -F'\t' 'NF >= 3 { print $1 " " $2 " " $3 }' | LC_ALL=C sort; }
ln_entries() { printf '%s\n' "$@" | ln_rows; }
ln_there() {
    local b
    b="$(git hash-object --no-filters "$REPO/$LNF")"
    d0164_filter < "$REPO/$LNF" | grep -niE "$TERMS164" | cut -d: -f1 | while read -r n; do printf '%s\t%s\t%s\n' "$b" "$LNF" "$n"; done | ln_rows
}
ln_guard() { local a b; a="$(ln_entries "$@")"; b="$(ln_there)"; [ -n "$a" ] && [ -n "$b" ] && [ "$a" = "$b" ]; }
ln_guard "${D0164_LINES[@]}" && ok "LN-g1: the keyed lines are the refused lines of $LNF, at its blob id" ||
    bad "LN-g1: REFIT D0164_LINES in tools/githooks/dterm.sh: $LNF is blob $(git hash-object --no-filters "$REPO/$LNF"), refused at the lines below (entries < / file >)" "$(diff <(ln_entries "${D0164_LINES[@]}") <(ln_there))"
IFS="$(printf '\t')" read -r lnb lnp lnn lnt <<< "${D0164_LINES[0]}"
lnx="$([ "${lnb:0:1}" = 0 ] && echo 1 || echo 0)${lnb:1}"
lnrow() { printf '%s\t%s\t%s\t%s' "$1" "$2" "$3" "$lnt"; }
LNALT=("$(lnrow "$lnx" "$lnp" "$lnn")" "${D0164_LINES[@]:1}")
[ "$(ln_entries "${LNALT[@]}" | grep -c .)" = "${#D0164_LINES[@]}" ] && ! ln_guard "${LNALT[@]}" && ok "LN-g2: the guard fails when one blob id is altered" || bad "LN-g2: the guard passes with an altered blob id"
upcommit "$LNF" "$REPO/$LNF"; REAL=1 up_passes "LN-a1: the keyed lines of ${LNF##*/} are let through"
(D0164_LINES=("${LNALT[@]}"); updiff | REAL=1 uphits) > /dev/null && ok "LN-b1: with an altered blob id the line is refused" || bad "LN-b1: the line passes with an altered blob id"
(D0164_LINES=("$(lnrow "$lnb" "$lnp" $((lnn + 1)))" "${D0164_LINES[@]:1}"); updiff | REAL=1 uphits) > /dev/null && ok "LN-b2: with another line number the line is refused" || bad "LN-b2: the line passes under another number"
(D0164_LINES=("$(lnrow "$lnb" packages/clib/other.jl "$lnn")" "${D0164_LINES[@]:1}"); updiff | REAL=1 uphits) > /dev/null && ok "LN-b3: with another path the line is refused" || bad "LN-b3: the line passes with another path"
{ cat "$REPO/$LNF"; echo "# more"; } > "$SCRATCH/lnmore"
upcommit "$LNF" "$SCRATCH/lnmore"; REAL=1 up_refused "LN-b4: the file changed below the keyed lines is read again"
upcommit packages/clib/copy.jl "$REPO/$LNF"; REAL=1 up_refused "LN-b5: the same blob at another path"
refused "LN-b6: the message text in any other stream" "$lnt"

echo "test_dterm: $pass ok, $fail failed"
[ "$fail" = 0 ] && [ "$pass" -gt 0 ]
