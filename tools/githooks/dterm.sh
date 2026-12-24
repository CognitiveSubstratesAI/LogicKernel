# tools/githooks/dterm.sh — the ONE definition of the D-0164 term grep (audit D-0164, D-0650 item 2).
# SOURCED, never executed, by tools/githooks/pre-push (the ci/<name> arm, rule 7) and tools/prepush.sh (step 6):
# both run   git diff ... | d0164_added | d0164_filter | grep -iE "$TERMS164"   so the two greps cannot drift apart.
#
#   TERMS164      the strong terms (case-insensitive, matched as substrings: D-0164's six, plus five words added by D-0652 item 1).
#   D0164_ALLOW   the EXACT-TOKEN ALLOWLIST: upstream identifiers and two phrases that contain a strong term
#                 only as a substring of an ordinary name/word. Reviewed once (D-0650 item 1); adding a token is a
#                 reviewed change to THIS file, with a row in tools/test_dterm.sh.
#   d0164_added   a `git diff --full-index` on stdin -> its added lines (see at the function), without those of a file that
#                 is upstream's own: its path AND its git blob id are an entry of tools/package_blobs.txt (audit D-1671 item 3).
#   d0164_filter  stdin -> stdout, line for line (plus one marker line per joined spelling, D-1616): every occurrence of an allowlisted token is deleted when it is a
#                 WHOLE token — the character before it and the character after it are not [A-Za-z0-9_] (or the
#                 line begins/ends there). A token with an identifier character glued to it (a longer name that
#                 merely contains it) keeps its text, so it still matches the strong terms (rows in tools/test_dterm.sh).
#                 The allowlist is matched exactly (case-sensitively); the strong-term match after it is -i.
#                 One guard (D0164_GUARD, below) keeps `ABOed` + ' run' + a word character refusing, although the
#                 token `ABOed` is allowlisted beside the phrase 'ABOed run' (audit D-0656 item 1).
#                 A line that holds a strong term OUTSIDE every allowlisted token still matches, whatever
#                 allowlisted tokens stand beside it.
#
# This file is assembled from pieces ('abo''rt'), so that it does not match its own grep.
TERMS164='seg''ment|SIG''SEGV|cra''sh|abo''rt|invalid term''_t|dies ''of|seg''fault|use-after''-free|heap-buf''fer|double ''free|memory cor''ruption'
D0164_ALLOW=(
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
    # upstream's wording about file paths in packages/clib/filesex.pl (a vendored library, copied byte for byte)
    'separate seg''ments in the path'
    # 2026-12-10, audit D-1362: public SWI-Prolog API (PL_abo''rt_hook, PL_abo''rt_unhook) and the upstream C name
    # cleanAbo''rtHooks, carried by the port as foreign-hook-list rows. Whole tokens only, never the bare word.
    'PL_abo''rt_hook'
    'PL_abo''rt_unhook'
    'cleanAbo''rtHooks'
    # 2026-12-10, audit D-1367 item 3 (Q1 token list, class A): six whole upstream identifiers found in the port's
    # comments and rows (the C function and ATOM names PL_abo''rt_process, close_on_abo''rt, the signal and hook-list
    # fields abo''rt_sig and _abo''rt_head, the C constant EXCEPT_ABO''RT, the C function printCra''shContext). Whole
    # tokens only: no bare word, no regex, no substring. The head field's longer name without the underscore is not listed.
    'PL_abo''rt_process'
    'close_on_abo''rt'
    'abo''rt_sig'
    '_abo''rt_head'
    'EXCEPT_ABO''RT'
    'printCra''shContext'
    # 2026-12-14, audit D-1456 item 1 (S02 term tokens): the C macro GCREQUEST_ABO''RT (pl-thread.h:73 of swipl-devel,
    # read there: `#define GCREQUEST_ABO''RT 0x04`, used in pl-thread.c:7270 and :7318), as a whole token; no bare word.
    'GCREQUEST_ABO''RT'
    # the same entry's neighbour, ONE exact line (D-1456 item 1): swipl-devel's tracer help table prints the row
    # { "a", "<abo''rt> to toplevel" } of pl-trace.c:908 as the line below (the two columns are padded by the "%-*s %-*s | %-*s %s"
    # of pl-trace.c:946), and test/core_lang/test_thr_a9_swipl.jl pins it byte for byte. The entry is that line's text
    # only (letters, the padding and the `|`), never the word and never the phrase alone: another line that holds
    # the phrase, or this line with the padding altered, still matches the strong terms.
    'a                 abo''rt to toplevel     | A              alternatives'
    # 2026-12-22, audit D-1616 item 1: whole upstream identifiers and whole quoted texts of swipl-devel, each read at
    # 18168e629eab (the file and line are named above each entry). Never a prefix, a regex, a bare word or a file.
    # src/pl-incl.h:2836, the macro of the tracer's action code
    'PL_TRACE_ACTION_ABO''RT'
    # src/pl-pro.c:582, the C function (called at src/pl-trace.c:613, :1506, :1999)
    'abo''rtProlog'
    # src/pl-trace.c:759 (FeedBack) and :1996 (Sfprintf), the echo of the key `a`, a whole C string literal
    '"abo''rt\n"'
    # the same literal of src/pl-trace.c:759 and :1996 as it is written inside a Python string (tools/mutants/*.py)
    '"abo''rt\\n"'
    # src/pl-trace.c:1987, the whole literal of the warning
    '"WARNING: s(stack) and e(xit).  Notably a(abo''rt) often works, but\n"'
    # src/pl-init.c:2157, the whole literal
    '"Recursive cra''sh; omitting cra''sh report\n"'
    # src/pl-init.c:2209, the whole literal
    '"\n\nPROLOG STACK (with arguments; may cra''sh if data is corrupted):\n"'
    # src/pl-trace.c:908, the whole literal of the help table's row for the key `a`
    '"abo''rt to toplevel"'
    # src/pl-trace.c:1920, the whole literal of the interrupt menu's first line
    '"a:           abo''rt         b:           break\n"'
    # 2026-12-22, audit D-1619 items 1 and 2, read at 18168e629eab. Exact texts only. Where the name is itself a
    # strong term or the call of one, the entry is one exact line or phrase of the port, never the bare name.
    # src/SWI-Prolog.h:1338, the public macro of PL_action
    'PL_ACTION_ABO''RT'
    # src/pl-fli.c:188-212, the three whole literals of check_term_t and check_user_term_t, as upstream writes them
    '"invalid term''_t %zd (out of range)"'
    '"invalid term''_t %zd (freed)"'
    '"invalid term''_t %zd (not in any foreign frame)"'
    # the same three literals of src/pl-fli.c:188-212 as src/pl-fli.jl writes them (Julia interpolation for %zd)
    '"invalid term''_t $t (out of range)"'
    '"invalid term''_t $t (freed)"'
    '"invalid term''_t $t (not in any foreign frame)"'
    # src/pl-setup.c:468, `case SIG''SEGV:` of is_fatal_signal: the port's one line for that case
    'sig == 11 && return true                            # SIG''SEGV'
    # src/pl-setup.c:464-478, the case list of is_fatal_signal, as its docstring names it
    '`SIGFPE`, `SIG''SEGV`, `SIGBUS`, `SIGILL`, `SIGSYS`'
    # src/pl-setup.c:469, the preprocessor condition inside is_fatal_signal
    'SIGBUS != SIG''SEGV'
    # src/pl-assert.c:87 (__assert_fail), the line of src/pl-assert.jl with its comment quoting the C call
    '_halt_exit!(gd, 128 + 6)                            # abo''rt()'
    # src/pl-init.c:2245 (vsysError) and :2311 (vfatalError), the same line of src/pl-init.jl one level deeper
    '_halt_exit!(gd, 128 + 6)                        # abo''rt()'
    # 2026-12-22, audit D-1620 items 1 and 2, read at 18168e629eab. Exact texts only.
    # src/pl-init.c:2154, `static bool running` of printCra''shContext: our field of PL_global_data (src/pl-global.jl:382)
    'printCra''shContext_running'
    # src/pl-init.c:2157, the literal listed above as it is escaped inside a double-quoted Python string (tools/mutants/INIT2b.py)
    '"Recursive cra''sh; omitting cra''sh report\\n\"'
    # src/swipl-ld.c:753, the usage text's line of the option -toplevel, without its indent and line end
    '-toplevel goal   (Prolog) abo''rt toplevel goal'
    # 2026-12-22, src/os/pl-cstack.c:848 and :852 (sigCra''shHandler): the label it passes to save_backtrace and to
    # printCra''shContext (src/os/pl-cstack.jl, the same two calls), with its quotes
    '"cra''sh"'
    # 2026-12-23, by the rule of D-1620, read at clib 1bf95202fc6b (the pin of 18168e629eab). Exact texts only.
    # packages/clib/uri.c:101, the macro of the characters allowed in a path part
    'CH_EX_SEG''MENT'
    # packages/clib/uri.c:77, the macro of the escape set
    'ESC_SEG''MENT'
    # packages/clib/uri.c:1543, the function's name
    'remove_last_seg''ment'
    # packages/clib/uri.c:1559, the function's name
    'removed_dot_seg''ments'
    # packages/clib/uri.c:63 and :1029, the atom ATOM_seg''ment as the port spells it
    'mk_sym(T, :seg''ment)'
    # packages/clib/uri.pl:174 and :182, upstream's comment (the title of RFC 3986 6.2.2.3)
    '6.2.2.3. Path Seg''ment Normalization'
    # packages/clib/uri.pl:298, upstream's comment of uri_encoded/3
    '`seg''ment`.  Besides  alphanumerical'
    # packages/clib/uri.pl:306, the same comment
    '$ seg''ment :'
    # packages/clib/uri.pl:298, the component name as the test calls uri_encoded/3 with it (test/library/test_s13curi_swipl.pl, row t43)
    "enc(seg""ment, 'a/b@c:d', B)"
    # packages/clib/rlimit.pl:45, upstream's comment of rlimit/4
    'size of data-seg''ment (bytes)'
    # packages/clib/time.pl:84, upstream's comment of call_with_time_limit/2
    'throw/1  to  abo''rt some'
    # packages/clib/esymbols.ic:497, the errno name in the port's table (packages/clib/nonblockio.jl)
    ':econnabo''rted'
    # 2026-12-24, the owner's typed word for these nine (the rule of D-1620): fixed upstream names, read at the pin, each with its upstream file and
    # line. Whole texts only: tools/test_dterm.sh refuses the word anywhere else and every near miss (rows "NINE-*").
    # packages/bdb/bdb4pl.c:926, the function's name (packages/bdb 94ebd05997e4)
    'abo''rt_transaction'
    # packages/jpl/src/main/c/jpl.c:3596, the native's name (packages/jpl f225c2a78bc6)
    'Java_org_jpl7_fli_Prolog_action_1abo''rt'
    # the same native's Java name, as RegisterNatives takes it (packages/jpl/jpl_fli.jl), with its quotes
    '"action_abo''rt"'
    # packages/clib/uri.c:1029, the comparison with that atom as the port writes it
    '_sym_is(w, :seg''ment)'
    # src/pl-fli.c:4941, the whole literal
    '"WARNING: mapped exception to abo''rt due to stack overflow\n"'
    # src/pl-vmi.c:5276, the whole literal
    '"Cannot wrap abo''rt exception\n"'
    # src/pl-event.h:42, the enumeration constant
    'PLEV_ABO''RT'
    # packages/protobufs/bootstrap/tests.pl:18, the predicate that the test calls (packages/protobufs 534af356789f)
    'test_seg''ment_messages'
    # packages/protobufs/demo/vector_demo.pl:386, the predicate in swipl's own listing of the file (test/library/test_s13protoex_swipl.out, row r01)
    'seg''ment_to_template/2'
)

# FAIL CLOSED (audit D-0652 item 1). A filter that emits nothing would pass every line to "no hit": a silent
# refusal-bypass. So d0164_filter PROVES ITSELF on every call, before it touches the stream: the probe line holds an
# allowlisted token next to a strong term; the output must be exactly the line with the token deleted and the strong
# term intact. If `sed` is missing, exits non-zero, emits nothing, or does anything else to the probe, the filter
# prints D0164_SENTINEL (a line that holds a strong term, so the caller's   | grep -iE "$TERMS164"   matches and the
# push is refused, with the reason in the refusal text) and drops the stream. The same sentinel follows the real
# stream when `sed` exits non-zero on it. The pipeline's status is the LAST stage's, so a non-zero status could not
# carry the refusal: the sentinel line does.
D0164_SENTINEL='D-0164 filter unavailable (sed -E or awk missing or broken): the term check cannot run, the push is refused (abo''rt by design)'

# THE `ABOed` GUARD (audit D-0656 item 1: the token is ADDED beside the phrase 'ABOed run', not substituted).
# (ABO = the first strong term of D-0164, spelled in pieces in the code; this comment must not match its own grep.)
# The token alone would delete `ABOed` inside `ABOed run9`, `ABOed runy` and `ABOed run_`, texts the phrase entry
# alone refuses (the phrase needs a non-word character after `run`); that would be a loosening. So BEFORE the token
# entries run, `ABOed` followed by ' run' and a word character is rewritten to `ABO_ed` (still holding a strong
# term, so the text still matches; `_` is a word character, so no allowlisted token can delete it: `prolog:ABO_ed`
# is not the token `prolog:ABO`). Any other `ABOed` stays a token like the rest. Applied inside the loop.
D0164_GUARD='s/abo''rted( run[A-Za-z0-9_])/abo''rt_ed\1/g'

# THE JOINED-PIECES RULE (audit D-1616 item 2). A term spelled as two or more quoted literals that are joined (Julia
# `*`, Python `+` or bare adjacency, shell adjacency, the arguments of `string(...)` and `join(...)`, also with escaped
# quotes) does not match the plain grep. d0164_join collapses every such join of one line and counts the strong terms
# before and after: more after means a term that no single piece holds, and the line is refused whatever the allowlist
# says (the marker it adds holds a term glued to identifier characters, which no allowlisted token can delete). One
# line only: a join that runs over a line break is not seen. A comma list outside string()/join() is not a join.
# A line that starts with the byte \035 comes from d0164_added for the two exempt files and is not checked for joins.
D0164_JOINED_MARK='joined_cra''sh_pieces (D-0164 refuses a term spelled in joined pieces)'
D0164_JOIN_AWK='
function hits(s,   t) { t = tolower(s); return gsub(re, "&", t) }
BEGIN { re = tolower(terms) }
substr($0, 1, 1) == "\035" { print substr($0, 2); next }
{
    c = $0
    do {
        prev = c
        gsub(/\\?[\042\047][ \t]*[*+]?[ \t]*\\?[\042\047]/, "", c)
        if (match(c, /(string|join)\(/)) {
            head = substr(c, 1, RSTART + RLENGTH - 1)
            tail = substr(c, RSTART + RLENGTH)
            gsub(/\\?[\042\047][ \t]*,[ \t]*\\?[\042\047]/, "", tail)
            c = head tail
        }
    } while (c != prev)
    if (hits(c) > hits($0)) print mark ": " $0
    print
}'
d0164_join() {
    LC_ALL=C awk -v terms="$TERMS164" -v mark="$D0164_JOINED_MARK" "$D0164_JOIN_AWK"
}

# UPSTREAM'S OWN FILES (audit D-1671 item 3). A file copied from the pinned upstream tree may hold the terms: its text is
# upstream's, public there. It is let through only when its path here AND its git blob id are one entry of the list
# tools/package_blobs.txt (`git ls-tree -r` lines of the pinned tree: blob id and upstream's path, and the path here when it
# is another one). The scan reads the list
# itself, nothing in the file or its name counts, and one changed byte is another blob id. The list is used only when
#   - its SHA-256 is D0164_LIST_SHA256 (a change of the list is a reviewed change to THIS file, as a token is),
#   - its first line names the commit tools/SWIPL_VERSION pins (a new pin needs a new list), and
#   - every line is well formed and lies under packages/, no path comes twice;
# otherwise no file is exempt and every added line is read. That the list IS upstream's tree is proved where there is an
# upstream checkout: tools/vendor_packages.sh check (run by tools/test_dterm.sh) and test/test_vendored_packages.jl.
# A list line with a second path (audit D-1674 item 1) is a file that lies at another path here: its entry is (blob id, the
# second path). That row gives nothing to any other path, upstream's path on the same line included.
D0164_LIST="$(cd "${BASH_SOURCE[0]%/*}" 2> /dev/null && pwd)/../package_blobs.txt"
D0164_PIN="${D0164_LIST%/*}/SWIPL_VERSION"
D0164_LIST_SHA256='065098a35bf835fb34ffe33e524247209b0a7a1eee22c4220ec5ce81fa32fa4e'
# stdin: the list; stdout: `<blob id><TAB><path here>` of each entry, only when the whole list is well formed
D0164_LIST_AWK='
NR == 1 { if (index($0, "# SWI-Prolog/swipl-devel " pin " ") != 1) { bad = 1; exit }; next }
/^#/ { next }
{
    n = split($0, f, "\t")
    if (n < 2 || n > 3 || !match($0, /^100(644|755) blob [0-9a-f]+\t/) || RLENGTH != 53) { bad = 1; exit }
    here = f[n]
    if (index(f[2], "packages/") != 1 || index(here, "packages/") != 1 || here in seen) { bad = 1; exit }
    seen[here] = 1
    out[++k] = substr($0, 13, 40) "\t" here
}
END { if (bad || !k) exit 1; for (i = 1; i <= k; i++) print out[i] }'
# d0164_upstream — print the entries, or nothing, a reason on stderr and status 1
d0164_upstream() {
    local text sum pin
    text="$(cat "$D0164_LIST" 2> /dev/null)" && [ -n "$text" ] &&
        sum="$(printf '%s\n' "$text" | sha256sum 2> /dev/null)" && [ "${sum%% *}" = "$D0164_LIST_SHA256" ] &&
        pin="$(sed -n 's/^commit: \([0-9a-f]*\)$/\1/p' "$D0164_PIN" 2> /dev/null)" && [ "${#pin}" = 40 ] &&
        printf '%s\n' "$text" | LC_ALL=C awk -v pin="$pin" "$D0164_LIST_AWK" && return 0
    echo "dterm: tools/package_blobs.txt is missing, unreadable, not the reviewed list or not the pin's: no file counts as upstream's copy" >&2
    return 1
}

# d0164_added — stdin: a `git diff --full-index`; stdout: its added lines (every `+` line inside a hunk). The callers feed this to
# d0164_filter. EXEMPT from the joined-pieces rule, by exact path and nothing wider: tools/githooks/dterm.sh and
# tools/test_dterm.sh, which are assembled from pieces on purpose so that they do not match their own grep. Their
# added lines are still grepped for the plain terms: they are only tagged with \035, which d0164_join reads.
# A file of the list above is skipped when the diff says so with certainty: a `diff --git` section whose `index` line
# carries the FULL new blob id (the callers pass --full-index) and whose `+++ b/<path>` is that entry's path. A rename, a
# copy, a rewrite, a binary section, a quoted path or an abbreviated id is never matched, so its added lines are read.
# The number of skipped files goes to stderr.
# A failing awk yields the sentinel (a broken or missing awk also fails the probe of d0164_filter).
# awk's input is the entries, one line \034, then the diff.
D0164_ADDED_AWK='
!started { if ($0 == "\034") started = 1; else own[$0] = 1; next }
/^diff --/ { hunk = 0; exempt = 0; listed = 0; blob = ""; plain = ($0 ~ /^diff --git /); next }
!hunk && /^index / { n = split($2, id, /\.\./); blob = (n == 2 && length(id[2]) == 40) ? id[2] : ""; next }
!hunk && /^(similarity |dissimilarity |rename |copy |Binary files |GIT binary patch)/ { plain = 0; next }
!hunk && /^\+\+\+ / {
    exempt = ($0 == "+++ b/tools/githooks/dterm.sh" || $0 == "+++ b/tools/test_dterm.sh")
    listed = (plain && blob != "" && substr($0, 1, 6) == "+++ b/" && ((blob "\t" substr($0, 7)) in own))
    skipped += listed
    next
}
/^@@/ { hunk = 1; next }
hunk && /^\+/ && !listed { print (exempt ? "\035" : "") $0 }
END {
    if (!started) exit 1
    if (skipped) print "dterm: " skipped " file(s) not read: each is upstream\047s own blob at its listed path (tools/package_blobs.txt)" > "/dev/stderr"
}'
d0164_added() {
    local own st
    own="$(d0164_upstream)" || own=""
    { [ -z "$own" ] || printf '%s\n' "$own"; printf '\034\n'; cat; } | LC_ALL=C awk "$D0164_ADDED_AWK"
    st="${PIPESTATUS[*]}"
    [ "$st" = "0 0" ] || printf '%s\n' "$D0164_SENTINEL"
}

# d0164_prog — print the sed program for D0164_ALLOW (nothing, and a non-zero status, when sed fails)
d0164_prog() {
    local t esc all n=0 prog=":a;$D0164_GUARD"
    # one sed for all entries (an entry holds no newline byte); a sed that loses or blanks a line fails here
    all="$(printf '%s\n' "${D0164_ALLOW[@]}" | sed 's/[][\.*^$(){}?+|/]/\\&/g')" || return 1
    while IFS= read -r esc; do
        [ -n "$esc" ] || return 1
        prog+=";s/(^|[^A-Za-z0-9_])${esc}([^A-Za-z0-9_]|\$)/\\1\\2/g"
        n=$((n + 1))
    done <<< "$all"
    [ "$n" = "${#D0164_ALLOW[@]}" ] || return 1
    prog+=';ta'
    printf '%s' "$prog"
}

# d0164_filter — see the header. Boundaries are consumed and put back (\1\2), and the substitution loops until
# nothing changes, so two allowlisted tokens separated by one character are both deleted. d0164_join runs first; the
# probe holds one line for each stage, so a missing or broken awk refuses as a missing or broken sed does.
d0164_filter() {
    local prog probe_in probe_join probe_out st
    probe_in="0 ${D0164_ALLOW[0]} SEG""MENT 0"        # token, a space, a strong term (upper case: the match is -i)
    probe_join='"se" * "gment"'                        # a joined spelling: d0164_join must mark it
    prog="$(d0164_prog)" && [ -n "$prog" ] &&
        probe_out="$(printf '%s\n' "$probe_in" "$probe_join" | d0164_join | sed -E "$prog")" &&
        [ "$probe_out" = "0  SEG""MENT 0"$'\n'"$D0164_JOINED_MARK: $probe_join"$'\n'"$probe_join" ] || {
        printf '%s\n' "$D0164_SENTINEL"
        while IFS= read -r _; do :; done              # drain the stream (no SIGPIPE upstream)
        return 0
    }
    d0164_join | sed -E "$prog"
    st="${PIPESTATUS[*]}"
    [ "$st" = "0 0" ] || printf '%s\n' "$D0164_SENTINEL"
}
