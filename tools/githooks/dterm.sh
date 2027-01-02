# tools/githooks/dterm.sh — the ONE definition of the D-0164 term grep (audit D-0164, D-0650 item 2).
# SOURCED, never executed, by tools/githooks/pre-push (the ci/<name> arm, rule 7) and tools/prepush.sh (step 6):
# both run   git diff ... | d0164_added | d0164_filter | grep -iE "$TERMS164"   so the two greps cannot drift apart.
#
#   TERMS164      the strong terms (case-insensitive, matched as substrings: D-0164's six, plus five words added by D-0652 item 1).
#   D0164_ALLOW   the EXACT-TOKEN ALLOWLIST: upstream identifiers and two phrases that contain a strong term
#                 only as a substring of an ordinary name/word. Reviewed once (D-0650 item 1); adding a token is a
#                 reviewed change to THIS file, with a row in tools/test_dterm.sh.
#   d0164_added   a `git diff --full-index` on stdin -> its added lines (see at the function), without those of a file that
#                 is upstream's own: its path AND its git blob id are an entry of tools/package_blobs.txt (audit D-1671 item 3) or of
#                 tools/swipl_test_blobs.txt (audit D-1697 item 1).
#                 From one line of one blob of ours it deletes one keyed token (D0164_LINES, audit D-1699 item 2).
#                 Nor is an added line read that is, whole, an entry of D0164_PATH_LINES at that entry's path (the owner's
#                 word of 2026-12-25), or a file that is an entry of D0164_BLOBS, by path and blob id.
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

# A NAME KEYED TO UPSTREAM'S FILE (audit D-1699 item 1). Each entry: `<blob id><TAB><upstream path><TAB><base name>`, an upstream
# test file whose NAME holds a term. The base name counts as a whole token, like an entry of D0164_ALLOW, only while the
# reviewed list of the test files (tools/swipl_test_blobs.txt) holds that blob id at vendor/swipl-devel/<upstream path>: the
# name then may stand in the rows and calls that are ours. No pattern; nothing else of the scan is changed. Adding one is a
# reviewed change to THIS file, with rows in tools/test_dterm.sh ("RD-*").
D0164_NAMED=(
    'e1ac41f349b909544302fa3d1b8aecb5baaf305a'$'\t''tests/debug/test_trace_redo_abo''rt.pl'$'\t''test_trace_redo_abo''rt.pl'
)
# d0164_named — the names of D0164_NAMED whose key holds, one a line
d0164_named() {
    local e b p t list
    list="$(d0164_upstream_tests)" || return 0
    for e in "${D0164_NAMED[@]}"; do
        IFS=$'\t' read -r b p t <<< "$e"
        case $'\n'"$list"$'\n' in
        *$'\n'"$b"$'\t'"vendor/swipl-devel/$p"$'\n'*) printf '%s\n' "$t" ;;
        esac
    done
}

# LINES OF OUR OWN FILES (audit D-1699 item 2). Each entry: `<blob id><TAB><path><TAB><line><TAB><whole token>`. The token is
# deleted only from the added line of that number of that path, and only while the file is that blob: d0164_added reads all
# three from the diff. A change of the file is another blob id, so THE ENTRY IS REFITTED (blob id, and the line numbers) with
# it; rows "LN-*" of tools/test_dterm.sh say so. Ruled: Winsock error 10053, its constant and upstream's message text.
# No pattern. Adding one is a reviewed change to THIS file.
D0164_LINES=(
    '689828c7aadbff280953c87c93ec60e32876d329'$'\t''packages/clib/nonblockio-win.jl'$'\t''22'$'\t''"Software caused connection abo''rt"'
    '689828c7aadbff280953c87c93ec60e32876d329'$'\t''packages/clib/nonblockio-win.jl'$'\t''92'$'\t'':wsaeconnabo''rted'
)

# EXACT LINES OF NAMED FILES (the owner's typed word, 2026-12-25, for this list and nothing else). Each entry is `<path>:<line>`: the
# added line is not read when it is that text from its first to its last byte, in the file of that path. The same line in
# another file, another indent, one character more or a second word on the line is read as before, and so is a commit
# message, which has no path. No pattern, no word by itself. Above each entry: the place in upstream's text that holds
# the name (xpce = packages/xpce, 5d3ebfc00). Adding one is a reviewed change to THIS file, with rows in tools/test_dterm.sh ("LINE-*").
D0164_PATH_LINES=(
    # xpce 5d3ebfc00 src/gra/arc.c:510
    'packages/xpce/src/gra/arc.jl:    cx = div(sx + ex + 1, 2)       # center of seg''ment line'
    # xpce 5d3ebfc00 src/gra/bezier.c:655
    'packages/xpce/src/gra/bezier.jl:compute_points_bezier), then test the event point against each seg''ment using distanceLineToPoint.  Passes if any seg''ment'
    # xpce 5d3ebfc00 src/gra/graphical.c:3706
    'packages/xpce/src/gra/graphical.jl:        NAME_draw, "Draw line seg''ment from (X1,Y1) to (X2,Y2)"'
    # xpce 5d3ebfc00 src/gra/line.c:400
    'packages/xpce/src/gra/line.jl:`extended` is 0, the distance to the line-seg''ment between the two points.'
    # xpce 5d3ebfc00 src/gra/line.c:512
    'packages/xpce/src/gra/line.jl:@pce function getDistanceLine(ln::Line, obj::PceAny, seg''ment::BoolObj)::PceInt'
    # xpce 5d3ebfc00 src/gra/line.c:520
    'packages/xpce/src/gra/line.jl:        extended = seg''ment != OFF'
    # xpce 5d3ebfc00 src/gra/line.c:658
    'packages/xpce/src/gra/line.jl:const T_distance_line = ["to=graphical|point|event", "seg''ment=[bool]"]'
    # xpce 5d3ebfc00 src/gra/line.c:690
    'packages/xpce/src/gra/line.jl:    SM(NAME_end, 1, "point", endLine, NAME_tip, "Set end-point of line seg''ment"),'
    # xpce 5d3ebfc00 src/gra/line.c:694
    'packages/xpce/src/gra/line.jl:    SM(NAME_start, 1, "point", startLine, NAME_tip, "Set start-point of line seg''ment"),'
    # xpce 5d3ebfc00 src/gra/path.c:920
    'packages/xpce/src/gra/path.jl:# PORT: path.c getSeg''mentPath'
    # xpce 5d3ebfc00 src/gra/path.c:920
    'packages/xpce/src/gra/path.jl:@pce function getSeg''mentPath(p::Path, pos::Point, accept::PceInt)::Union{Nothing, Point}'
    # xpce 5d3ebfc00 src/gra/path.c:1386
    'packages/xpce/src/gra/path.jl:# PORT: path.c T_seg''ment as T_seg''ment_path'
    # xpce 5d3ebfc00 src/gra/path.c:1386 (our name T_seg''ment_path holds upstream's T_seg''ment)
    'packages/xpce/src/gra/path.jl:const T_seg''ment_path = ["near=point|event", "accept=[0..]"]'
    # xpce 5d3ebfc00 src/gra/path.c:1458
    'packages/xpce/src/gra/path.jl:        NAME_seg''ment, 2, "point", T_seg''ment_path, getSeg''mentPath,'
    # xpce 5d3ebfc00 src/gra/path.c:1459
    'packages/xpce/src/gra/path.jl:        NAME_event, "Return start-point of closest line-seg''ment"'
    # xpce 5d3ebfc00 src/gra/pathseg.c:39
    'packages/xpce/src/gra/pathseg.jl:# Path seg''ments.  A path'\''s <-points is a chain of points.  A plain point is a straight line to it from the previous point.'
    # xpce 5d3ebfc00 src/gra/visual.c:282
    'packages/xpce/src/gra/visual.jl:        NAME_abo''rt, "Send a ->reset to all contained objects"),'
    # xpce 5d3ebfc00 src/h/graphics.h:1374
    'packages/xpce/src/h/graphics.jl:# PORT: graphics.h iseg''ment'
    # xpce 5d3ebfc00 src/h/graphics.h:1374
    'packages/xpce/src/h/graphics.jl:mutable struct iseg''ment'
    # xpce 5d3ebfc00 src/h/interface.h:350
    'packages/xpce/src/h/interface.jl:# PORT: interface.h HOST_ABO''RT'
    # xpce 5d3ebfc00 src/h/interface.h:350
    'packages/xpce/src/h/interface.jl:const HOST_ABO''RT = 6               # abo''rt, return to toplevel'
    # xpce 5d3ebfc00 src/gra/visual.c:282
    'packages/xpce/src/h/names.jl:const NAME_abo''rt = BUILTIN_NAME("abo''rt")'
    # xpce 5d3ebfc00 src/ker/self.c:1259
    'packages/xpce/src/h/names.jl:const NAME_cra''sh = BUILTIN_NAME("cra''sh")'
    # xpce 5d3ebfc00 src/gra/path.c:1458
    'packages/xpce/src/h/names.jl:const NAME_seg''ment = BUILTIN_NAME("seg''ment")'
    # xpce 5d3ebfc00 src/men/menu.c:628
    'packages/xpce/src/h/names.jl:const NAME_seg''mentBackground = BUILTIN_NAME("seg''ment_background")'
    # xpce 5d3ebfc00 src/men/menu.c:633
    'packages/xpce/src/h/names.jl:const NAME_seg''mentBorder = BUILTIN_NAME("seg''ment_border")'
    # xpce 5d3ebfc00 src/men/menu.c:626
    'packages/xpce/src/h/names.jl:const NAME_seg''mentPressed = BUILTIN_NAME("seg''ment_pressed")'
    # xpce 5d3ebfc00 src/ker/trace.c:88
    'packages/xpce/src/ker/trace.jl:    writef(" a\t\tabo''rt\t\tAbo''rt to host-language toplevel\n")'
    # xpce 5d3ebfc00 src/ker/trace.c:146
    'packages/xpce/src/ker/trace.jl:            if hostAction(HOST_ABO''RT) == 0'
    # xpce 5d3ebfc00 src/ker/trace.c:147
    'packages/xpce/src/ker/trace.jl:                sendPCE(HostObject(), NAME_abo''rt)'
    # xpce 5d3ebfc00 src/men/menu.c:606
    'packages/xpce/src/men/menu.jl:# PORT: menu.c seg''ment_radius'
    # xpce 5d3ebfc00 src/men/menu.c:606
    'packages/xpce/src/men/menu.jl:@pce function seg''ment_radius(m::Menu)::Int'
    # xpce 5d3ebfc00 src/men/menu.c:626
    'packages/xpce/src/men/menu.jl:        fill = getClassVariableValueObject(m, NAME_seg''mentPressed)'
    # xpce 5d3ebfc00 src/men/menu.c:628
    'packages/xpce/src/men/menu.jl:        fill = getClassVariableValueObject(m, NAME_seg''mentBackground)'
    # xpce 5d3ebfc00 src/men/menu.c:633
    'packages/xpce/src/men/menu.jl:        border = getClassVariableValueObject(m, NAME_seg''mentBorder)'
    # xpce 5d3ebfc00 src/men/menu.c:640
    'packages/xpce/src/men/menu.jl:    r_smooth_box(x, y, w, h, seg''ment_radius(m), fill)'
    # xpce 5d3ebfc00 src/men/menu.c:994
    'packages/xpce/src/men/menu.jl:    old = r_colour(getClassVariableValueObject(m, NAME_seg''mentBorder))'
    # xpce 5d3ebfc00 src/men/menu.c:804
    'packages/xpce/src/men/menu.jl:            bg = getClassVariableValueObject(m, NAME_seg''mentPressed)'
    # xpce 5d3ebfc00 src/men/menu.c:1404
    'packages/xpce/src/men/menu.jl:            r = seg''ment_radius(m) - 1'
    # xpce 5d3ebfc00 src/men/menu.c:993
    'packages/xpce/src/men/menu.jl:    bg = getClassVariableValueObject(m, NAME_seg''mentBackground)'
    # xpce 5d3ebfc00 src/men/menu.c:1000
    'packages/xpce/src/men/menu.jl:    r_smooth_box(x, y, w, h, seg''ment_radius(m), bg)'
    # xpce 5d3ebfc00 src/men/menu.c:1404
    'packages/xpce/src/men/menu.jl:        r = seg''ment_radius(m)'
    # xpce 5d3ebfc00 src/men/menu.c:2945
    'packages/xpce/src/men/menu.jl:        "Fill of a selected radio button, check box or seg''ment"'
    # xpce 5d3ebfc00 src/men/menu.c:2952
    'packages/xpce/src/men/menu.jl:        NAME_seg''mentBackground, "colour", "ui_button_background",'
    # xpce 5d3ebfc00 src/men/menu.c:2954
    'packages/xpce/src/men/menu.jl:        NAME_seg''mentBorder, "colour", "ui_separator",'
    # xpce 5d3ebfc00 src/men/menu.c:2955
    'packages/xpce/src/men/menu.jl:        "Outline of a choice menu and the lines between its seg''ments"'
    # xpce 5d3ebfc00 src/men/menu.c:2956
    'packages/xpce/src/men/menu.jl:        NAME_seg''mentPressed, "colour", "ui_button_pressed",'
    # xpce 5d3ebfc00 src/men/menu.c:2957
    'packages/xpce/src/men/menu.jl:        "Fill of a seg''ment of a choice menu while pressed"'
    # xpce 5d3ebfc00 src/men/menubar.c:956
    'packages/xpce/src/men/menubar.jl:    SM(NAME_reset, 0, nothing, resetMenuBar, NAME_abo''rt, "Reset menubar after an abo''rt"),'
    # xpce 5d3ebfc00 src/men/popup.c:787
    'packages/xpce/src/men/popup.jl:    SM(NAME_reset, 0, nothing, resetPopup, NAME_reset, "Close popup after an abo''rt")'
    # xpce 5d3ebfc00 src/men/textitem.c:1996
    'packages/xpce/src/men/textitem.jl:        NAME_abo''rt, "Remove completer"'
    # xpce 5d3ebfc00 src/men/textitem.c:1996
    'packages/xpce/src/men/textitem.jl:    SM(NAME_reset, 0, nothing, quitCompleterDialogItem, NAME_abo''rt, "Remove completer"),'
    # xpce 5d3ebfc00 src/msg/var.c:135
    'packages/xpce/src/msg/var.jl:    IV(NAME_GlobalValue, "any", IV_GET, NAME_abo''rt, "Global value of the var")'
    # xpce 5d3ebfc00 src/sdl/sdlaudio.c:214
    'packages/xpce/src/sdl/sdlaudio.jl:SDL_sound'\''s CoreAudio decoder (macOS) cra''shes on a NULL extension, so we pass "" if there is none.  An extension that matches no decoder'
    # xpce 5d3ebfc00 src/sdl/sdlcamera.c:393
    'packages/xpce/src/sdl/sdlcamera.jl:# Like the MJPG of many webcams, the JPEG has no Huffman tables (DHT seg''ments): the decoder must use the standard tables, which'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:1578
    'packages/xpce/src/sdl/sdldraw.jl:# PORT: sdldraw.c r_3d_seg''ments'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:1578
    'packages/xpce/src/sdl/sdldraw.jl:@pce function r_3d_seg''ments('
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:1578
    'packages/xpce/src/sdl/sdldraw.jl:    n::Int, s::AbstractVector{iseg''ment}, e::Elevation, light::Int'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:2456
    'packages/xpce/src/sdl/sdldraw.jl:# PORT: sdldraw.c distance_seg''ment_point'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:2456
    'packages/xpce/src/sdl/sdldraw.jl:function distance_seg''ment_point('
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:2506
    'packages/xpce/src/sdl/sdldraw.jl:        dist = distance_seg''ment_point(cx, cy, nx, ny, x, y)'
    # xpce 5d3ebfc00 src/sdl/sdlvideo.c:131
    'packages/xpce/src/sdl/sdlvideo.jl:    interrupt::Threads.Atomic{Int}     # abo''rt blocking calls'
    # xpce 5d3ebfc00 src/sdl/vid_ffmpeg.c:917
    'packages/xpce/src/sdl/vid_ffmpeg.jl:few short seg''ments.'
    # xpce 5d3ebfc00 src/sdl/vid_ffmpeg.c:933
    'packages/xpce/src/sdl/vid_ffmpeg.jl:            av_dict_set(d, "hls_flags", "delete_seg''ments", 0)'
    # xpce 5d3ebfc00 src/txt/editor.c:2626
    'packages/xpce/src/txt/editor.jl:    abo''rtIsearchEditor(e, OFF)'
    # xpce 5d3ebfc00 src/txt/editor.c:3684
    'packages/xpce/src/txt/editor.jl:# PORT: editor.c abo''rtIsearchEditor'
    # xpce 5d3ebfc00 src/txt/editor.c:3684
    'packages/xpce/src/txt/editor.jl:@pce function abo''rtIsearchEditor(e::Editor, save_mark::BoolObj)::status'
    # xpce 5d3ebfc00 src/txt/editor.c:3703
    'packages/xpce/src/txt/editor.jl:        abo''rtIsearchEditor(e, save_mark)'
    # xpce 5d3ebfc00 src/txt/editor.c:2626
    'packages/xpce/src/txt/editor.jl:        abo''rtIsearchEditor(e, OFF)'
    # xpce 5d3ebfc00 src/txt/keybinding.c:593
    'packages/xpce/src/txt/keybinding.jl:        NAME_abo''rt, "Reset <-receiver and <-prefix"),'
    # xpce 5d3ebfc00 src/txt/terminal.c:2561
    'packages/xpce/src/txt/terminal_2.jl:    # abo''rt: give back view and hit'
    # xpce 5d3ebfc00 src/txt/terminal.c:7382
    'packages/xpce/src/txt/terminal_5.jl:            # Count characters in this same-flags + same-armed seg''ment and build its UTF-8 span. Wide-char placeholders (code==0)'
    # xpce 5d3ebfc00 src/txt/terminal.c:7385
    'packages/xpce/src/txt/terminal_5.jl:            # inherit the preceding cell'\''s flags and are skipped in the UTF-8 output. We walk both the char array (seg''ment) and'
    # xpce 5d3ebfc00 src/txt/terminal.c:7389
    'packages/xpce/src/txt/terminal_5.jl:            seg''ment = 0'
    # xpce 5d3ebfc00 src/txt/terminal.c:7389
    'packages/xpce/src/txt/terminal_5.jl:            while seg''ment < left'
    # xpce 5d3ebfc00 src/txt/terminal.c:7390
    'packages/xpce/src/txt/terminal_5.jl:                cell = s[seg''ment + 1]'
    # xpce 5d3ebfc00 src/txt/terminal.c:7393
    'packages/xpce/src/txt/terminal_5.jl:                # status; keep them in the current seg''ment so a wide glyph and its placeholder share one r_clear + paint_chunks'
    # xpce 5d3ebfc00 src/txt/terminal.c:7399
    'packages/xpce/src/txt/terminal_5.jl:                    cell_armed = start + seg''ment >= armed_from && start + seg''ment < armed_to'
    # xpce 5d3ebfc00 src/txt/terminal.c:7389
    'packages/xpce/src/txt/terminal_5.jl:                seg''ment += 1'
    # xpce 5d3ebfc00 src/txt/terminal.c:7423
    'packages/xpce/src/txt/terminal_5.jl:            cx[] = trunc(Int, cx[] + chars_columns(s, seg''ment) * b.cw)'
    # xpce 5d3ebfc00 src/txt/terminal.c:7429
    'packages/xpce/src/txt/terminal_5.jl:                    while ci < seg''ment'
    # xpce 5d3ebfc00 src/txt/terminal.c:7435
    'packages/xpce/src/txt/terminal_5.jl:                        while ci < seg''ment && s[ci + 1].flags.width == 0 &&'
    # xpce 5d3ebfc00 src/txt/terminal.c:7443
    'packages/xpce/src/txt/terminal_5.jl:                s, seg''ment, text[t:(ut - 1)], ulen, x0, ty, ty - b.cb, b.ch, icw, font,'
    # xpce 5d3ebfc00 src/txt/terminal.c:7377
    'packages/xpce/src/txt/terminal_5.jl:            start += seg''ment'
    # xpce 5d3ebfc00 src/txt/terminal.c:7876
    'packages/xpce/src/txt/terminal_5.jl:Sum display column widths for `len` text_char_terminal cells. Used by the paint loop for fixed-font line seg''ments where each cell may have a'
    # xpce 5d3ebfc00 src/txt/textbuffer.c:1799
    'packages/xpce/src/txt/textbuffer.jl:        nbreaks < MAX_WORDS - 1 && (nbreaks += 1)      # avoid cra''sh'
    # xpce 5d3ebfc00 src/txt/textbuffer.c:2006; xpce 5d3ebfc00 src/txt/textbuffer.c:2025
    'packages/xpce/src/txt/textbuffer.jl:        for seg''ment in 0:2'
    # xpce 5d3ebfc00 src/txt/textimage.c:2640
    'packages/xpce/src/txt/textimage.jl:        DEFAULT, "Reset <-pointed after an abo''rt"),'
    # xpce 5d3ebfc00 src/win/window.c:2941
    'packages/xpce/src/win/window.jl:    SM(NAME_reset, 0, nothing, resetWindow, DEFAULT, "Reset window after an abo''rt"),'
    # xpce 5d3ebfc00 src/men/menu.c:2952
    'packages/xpce/test/booted_menus.jl:    (:ClassMenu, X.NAME_seg''mentBackground, c("choice_bg")),'
    # xpce 5d3ebfc00 src/men/menu.c:2954
    'packages/xpce/test/booted_menus.jl:    (:ClassMenu, X.NAME_seg''mentBorder, c("choice_border")),'
    # xpce 5d3ebfc00 src/men/menu.c:2956
    'packages/xpce/test/booted_menus.jl:    (:ClassMenu, X.NAME_seg''mentPressed, c("choice_pressed")),'
    # system constant (Win32 error name), in upstream's comment swipl-devel af9e2e7e packages/libedit/libedit4pl.c:1438
    'packages/libedit/libedit4pl-win.jl:    w.get_overlapped_result(hPipe, ov, true)                    # ERROR_OPERATION_ABO''RTED'
    # xpce 5d3ebfc00 src/men/menu.c:606 (our test calls the ported name)
    'packages/xpce/test/test_menu.jl:    @test place(m, member(m, 2)) == (68, 0, 68, 20) && X.seg''ment_radius(m) == 6'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:2456 (our test calls the ported name)
    'packages/xpce/test/test_sdldraw.jl:    @test X.distance_seg''ment_point(0.0, 0.0, 10.0, 0.0, 5.0, 3.0) == 3'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:2456 (our test calls the ported name)
    'packages/xpce/test/test_sdldraw.jl:    @test X.distance_seg''ment_point(0.0, 0.0, 10.0, 0.0, 13.0, 4.0) == 5'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:2456 (our test calls the ported name)
    'packages/xpce/test/test_sdldraw.jl:    @test X.distance_seg''ment_point(1.0, 1.0, 1.0, 1.0, 4.0, 5.0) == 5'
    # xpce 5d3ebfc00 src/h/graphics.h:1374 (our test uses the ported name)
    'packages/xpce/test/test_sdldraw.jl:        s = [X.iseg''ment(2, 3, 8, 3), X.iseg''ment(8, 3, 8, 9), X.iseg''ment(8, 9, 14, 9)]'
    # xpce 5d3ebfc00 src/sdl/sdldraw.c:1578 (our test calls the ported name)
    'packages/xpce/test/test_sdldraw.jl:        px = drawing(() -> X.r_3d_seg''ments(2, s, elevation(1), 0))'
    # xpce 5d3ebfc00 src/ker/trace.c:88
    'packages/xpce/test/test_trace.jl:        "\nXPCE Tracer options:\n a\t\tabo''rt\t\tAbo''rt to host-language toplevel\n", out'
    # xpce 5d3ebfc00 src/sdl/vid_ffmpeg.c:933
    'packages/xpce/test/test_vid_ffmpeg.jl:        ["hls_time" => "2", "hls_list_size" => "6", "hls_flags" => "delete_seg''ments"]'
    # swipl-devel af9e2e7e src/pl-ext.c:63 (name in our NOT PORTED line, needed as such)
    'src/pl-ext.jl:# NOT PORTED: `pl_cra''sh` (`#if O_DEBUG`), which writes to address 0 to show how the system reacts.'
    # swipl-devel af9e2e7e packages/ssl/test_ssl.pl:303
    'packages/ssl/test_ssl.pl:'$'\t''    thread_signal(Id, abo''rt),'
    # swipl-devel af9e2e7e packages/ssl/test_ssl.pl:651
    'packages/ssl/test_ssl.pl:abo''rt_verify_hook(_,_,_,_,Error):-'
    # swipl-devel af9e2e7e packages/ssl/test_ssl.pl:751
    'packages/ssl/test_ssl.pl:test('\''Confirm that a failure in the verification callback triggers a connection abo''rt'\'', Status = error(_)):-'
    # swipl-devel af9e2e7e packages/ssl/test_ssl.pl:754
    'packages/ssl/test_ssl.pl:test('\''Confirm that an exception in the verification callback triggers a connection abo''rt'\'', Status = error(_)):-'
    # swipl-devel af9e2e7e packages/ssl/test_ssl.pl:755
    'packages/ssl/test_ssl.pl:    do_verification_test(17, try_ssl_client('\''www.example.com'\'', abo''rt_verify_hook), _, Status).'
    # upstream file name: xpce 5d3ebfc00 prolog/lib/trace/icons/abo''rt.svg (a row of the package list)
    'tools/package_blobs.txt:100644 blob 671f5908fd748a79754c2bf660df6d9eb0ecf20e'$'\t''packages/xpce/prolog/lib/trace/icons/abo''rt.svg'
    # system constant ECONNABO''RTED (errno); symbol as upstream swipl-devel af9e2e7e packages/clib/nonblockio.c:733
    'packages/clib/nonblockio.jl:        Libc.ENETUNREACH => :enetunreach, Libc.ECONNABO''RTED => :econnabo''rted,'
    # swipl-devel 18168e629eab src/pl-pro.c:592-594 (the ball unwind/1 of an ended goal)
    'test/core_lang/test_s13divwam_print_wb.jl:# fails counts as printed, pl-error.c:1054-1057) and the more urgent of the two balls stays pending: the abo''rt'
    # swipl-devel 18168e629eab src/pl-pro.c:592-594
    'test/core_lang/test_s13divwam_print_wb.jl:    # an abo''rt: its class is above the pending error/2'\''s, so it replaces it in `exception_bin` (pl-fli.c PL_raise_exception,'
    # swipl-devel 18168e629eab src/pl-pro.c:592-594 (ATOM_abo''rt)
    'test/core_lang/test_s13divwam_print_wb.jl:    abo''rt = LK.mk_expr(_DWP, _DWP[LK.mk_sym(_DWP, :unwind), LK.mk_sym(_DWP, :abo''rt)])'
    # swipl-devel 18168e629eab src/pl-pro.c:597 (the ball is raised)
    'test/core_lang/test_s13divwam_print_wb.jl:    body = LK.mk_expr(_DWP, _DWP[LK.mk_sym(_DWP, :throw), abo''rt])'
    # swipl-devel 18168e629eab src/pl-vmi.c:5089-5091 (the text swipl writes)
    'test/core_lang/test_s13divwam_print_wb.jl:    @test text == "Could not print message for exception:\n\tunwind(abo''rt)\n"'
    # xpce 5d3ebfc00 src/ker/debug.c:56
    'packages/xpce/src/ker/debug.jl:        msg = "Seg''mentation violation"'
    # xpce 5d3ebfc00 src/ker/self.c:250
    'packages/xpce/src/ker/self.jl:# PORT: self.c cra''shPce'
    # xpce 5d3ebfc00 src/ker/self.c:250
    'packages/xpce/src/ker/self.jl:@pce function cra''shPce(pce::Pce)::status'
    # xpce 5d3ebfc00 src/ker/self.c:1259
    'packages/xpce/src/ker/self.jl:        NAME_cra''sh, 0, nothing, cra''shPce,'
    # xpce 5d3ebfc00 src/ker/self.c:1260
    'packages/xpce/src/ker/self.jl:        NAME_debugging, "Write in an illegal address to force a cra''sh"'
    # swipl-devel af9e2e7e src/pl-alloc.c:717-718, the text of a full stack without room for its ball
    'src/pl-alloc.jl:            "ERROR: Out of global-stack.\nERROR: No room for exception term.  Abo''rting.\n"'
    # the same text, expected
    'test/core_lang/test_s13rule1o_wb.jl:        "ERROR: Out of global-stack.\nERROR: No room for exception term.  Abo''rting.\n"'
    # the same text, expected
    'test/core_lang/test_stack_limit.jl:        "\nERROR: Out of global-stack.\nERROR: No room for exception term.  Abo''rting.\n" *'
    # swipl-devel af9e2e7e src/pl-event.c:81, the name of the event
    'test/core_lang/test_s13rule1f_wb.jl:    @test _f1_call(db, "nb_setval(s13r1f, 0), prolog_listen(abo''rt, nb_setval(s13r1f, 1))")'
    # swipl-devel af9e2e7e src/pl-trace.c, the echo of the key a, quoted from src/pl-trace.jl
    'tools/mutants/S13RULE1I.py:         old="            PutString(\"abo''rt\\n\", out)                       # the echo of the key a\n",'
    'tools/mutants/S13RULE1I.py:         new="            PutString(\"abo''rt\\n\", out)\n            unblockSignal(sig)\n"),'
    # a row of ours, named after upstream's stream property close_on_abo''rt/1 (swipl-devel af9e2e7e src/os/pl-file.c)
    'test/core_lang/test_s13keys_sset.out:t_close_on_abo''rt [instantiation_error,set_stream(stream,close_on_abo''rt(1)),set_stream(stream,close_on_abo''rt(on)),set_stream(stream,close_on_abo''rt(off)),set_stream(stream,close_on_abo''rt(true)),set_stream(stream,close_on_abo''rt(false))]-stream_property(stream,close_on_abo''rt(false))'
    # the same row
    'test/core_lang/test_s13keys_sset.pl:t_close_on_abo''rt(R) :- o([close_on_abo''rt(_), close_on_abo''rt(1), close_on_abo''rt(on), close_on_abo''rt(off), close_on_abo''rt(true), close_on_abo''rt(false)], close_on_abo''rt(_), R).'
    'test/core_lang/test_s13keys_sset.pl:      t_close_on_abo''rt, t_record_position, t_record_position_on, t_line_position, t_file_name, t_timeout, t_timeout_float, t_timeout_neg, t_timeout_big, t_tty, t_encoding,'
    # a test title: the ball of a full stack is the atom
    'test/core_lang/test_s13rule1o_wb.jl:@testset "a ball without room is the atom abo''rt" begin'
    # a fault row of ours
    'tools/mutants/S13FIXD5.py:    dict(id="A1 the cells upstream refuses take the ball'\''s room (KILL a01, a02, a03: abo''rt)", file=AL,'
    # a fault row of ours
    'tools/mutants/S13RULE1O.py:    dict(id="S13RULE1O-R5 the ball is laid without room (KILL the abo''rt row)", file=AL, targets=[TW, OV, SO],'
    # the name of upstream's own test unit (packages/clib test_udp_sockets.pl, V11.0.4), in a comment of ours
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
    # xpce 9f4ccff04 src/ker/debug.c:40-72,86: debug.c's own text and signal name (errorSignal, catchErrorSignals)
    'packages/xpce/src/ker/debug.jl:const SIG''SEGV = 11'
    # xpce 9f4ccff04 src/ker/debug.c:40-72,86: debug.c's own text and signal name (errorSignal, catchErrorSignals)
    'packages/xpce/src/ker/debug.jl:    elseif sig === SIG''SEGV'
    # xpce 9f4ccff04 src/ker/debug.c:40-72,86: debug.c's own text and signal name (errorSignal, catchErrorSignals)
    'packages/xpce/src/ker/debug.jl:    hostAction(HOST_SIGNAL, SIG''SEGV, handler)'
    # xpce 9f4ccff04 src/ker/self.c:250,1259: the text errorSignal gives the fault that self.c's method makes; here it is thrown (DIVERGES)
    'packages/xpce/src/ker/self.jl:    error("Seg''mentation violation")'
    # xpce 9f4ccff04 src/unx/socket.c:114: socket.c's text of the error 10053
    'packages/xpce/src/unx/socket.jl:        (10053, "Software caused connection abo''rt"),          # WSAECONNABO''RTED'
    # xpce 9f4ccff04 src/ker/declarations.c:487: the C's summary of class line
    'packages/xpce/src/ker/declarations.jl:        "Line seg''ment"'
    # xpce 9f4ccff04 debug.c:56, self.c:250, socket.c:114, declarations.c:487: our test of the texts above
    'packages/xpce/test/test_socket.jl:@testset "the fault texts and rows (debug.c errorSignal, self.c cra''shPce, socket.c wsock_err_list)" begin'
    # xpce 9f4ccff04 debug.c:56, self.c:250, socket.c:114, declarations.c:487: our test of the texts above
    'packages/xpce/test/test_socket.jl:    @test X.hasSendMethodObject(X.GD.PCE, X.NAME_cra''sh)'
    # xpce 9f4ccff04 debug.c:56, self.c:250, socket.c:114, declarations.c:487: our test of the texts above
    'packages/xpce/test/test_socket.jl:    @test_throws ErrorException("Seg''mentation violation") X.cra''shPce(X.GD.PCE)'
    # xpce 9f4ccff04 debug.c:56, self.c:250, socket.c:114, declarations.c:487: our test of the texts above
    'packages/xpce/test/test_socket.jl:    @test SEEN == [(X.NAME_signal, "Seg''mentation violation"), (X.NAME_signal, "Floating point exception")]'
    # xpce 9f4ccff04 debug.c:56, self.c:250, socket.c:114, declarations.c:487: our test of the texts above
    'packages/xpce/test/test_socket.jl:    @test X.strName(X.GD.ClassLine.summary) == "Line seg''ment"'
    # xpce 9f4ccff04 debug.c:56, self.c:250, socket.c:114, declarations.c:487: our test of the texts above
    'packages/xpce/test/test_socket.jl:    @test rows == ["Software caused connection abo''rt"]'
    # xpce 9f4ccff04 -: a fault row of ours that breaks one of the texts above
    'tools/mutants/S13XLAST.py:    m('\''D1'\'', '\''signal 11 has no text'\'', D, '\''msg = "Seg''mentation violation"\n'\'', '\''msg = string(sig)\n'\'', TARGETS),'
    # xpce 9f4ccff04 -: a fault row of ours that breaks one of the texts above
    'tools/mutants/S13XLAST.py:    m('\''S1'\'', '\''the row has another selector'\'', S, '\''NAME_cra''sh, 0, nothing, cra''shPce,'\'', '\''NAME_fail, 0, nothing, cra''shPce,'\'', TARGETS),'
    # xpce 9f4ccff04 -: a fault row of ours that breaks one of the texts above
    'tools/mutants/S13XLAST.py:    m('\''S2'\'', '\''the method fails instead'\'', S, '\''error("Seg''mentation violation")'\'', '\''return FAIL'\'', TARGETS),'
    # xpce 9f4ccff04 -: a fault row of ours that breaks one of the texts above
    'tools/mutants/S13XLAST.py:    m('\''C1'\'', "class line has another summary", C, '\''"Line seg''ment"\n'\'', '\''"Line"\n'\'', TARGETS),'
    # swipl's own names in the autoload indexes and their test (the owner's yes, 30 December)
    'packages/pengines/INDEX.pl:index(pengine_abo''rt(?), pengines, pengines).'
    'packages/stomp/INDEX.pl:index(stomp_abo''rt(?,?), stomp, stomp).'
    'test/library/test_s13index_swipl.out:INDEX.pl	path_seg''ments_atom/2 prolog_source prolog_source'
    'test/library/test_s13index_swipl.out:ext/pengines/INDEX.pl	pengine_abo''rt/1 pengines pengines'
    'test/library/test_s13index_swipl.out:ext/stomp/INDEX.pl	stomp_abo''rt/2 stomp stomp'
    # recorded sessions and message texts of swipl (the owner's yes, 30 December)
    'test/library/s13oddtop_gen.py:            "atom_chars(X, [a|_]).", "throw(time_limit_exceeded).", "throw(unwind(halt(3))).", "abo''rt.", "char_code(X, -1).",'
    'test/library/test_s13oddtop_3_swipl.in:|abo''rt.'
    'test/library/test_s13oddtop_5_swipl.out:trace-14	0	\ntrue.\n\nX = 2.\n\ndone\ntrue.\n\n\n	   Call: (13) p(_N) ? Trace commands:\n+                 set spy point         | -              clear spy point\n/c|e|r|f|u|a goal find goal at port     | .              repeat find\na                 abo''rt to toplevel     | A              alternatives\nb                 break (new toplevel)  | c (ret, space) creep to next port\n[depth] d         depth for printing    | e              exit Prolog\nf                 make goal fail        | [depth] g      backtrace (-N from top)\nh (?)             help                  | i              ignore current goal\nl                 leap to spy point     | L              list current goal\n[level] r         retry goal [at level] | s              skip over\n[level] S         save goal [at level]  | u              up (complete goal)\np                 print goals           | w              (quoted) write goals\nm                 exception details     | C              toggle show context\n   Call: (13) p(_N) ?    Call: (14) q(_N) ?    Exit: (14) q(1) ?    Call: (14) r(1) ?    Fail: (14) r(1) ?    Redo: (14) q(_N) ?    Exit: (14) q(2) ?    Call: (14) r(2) ?    Exit: (14) r(2) ?    Exit: (13) p(2) ? '
    'test/library/test_s13oddtop_5_swipl.out:trace-15	0	\ntrue.\n\nX = 2.\n\ndone\ntrue.\n\n\n	   Call: (13) p(_N) ? Trace commands:\n+                 set spy point         | -              clear spy point\n/c|e|r|f|u|a goal find goal at port     | .              repeat find\na                 abo''rt to toplevel     | A              alternatives\nb                 break (new toplevel)  | c (ret, space) creep to next port\n[depth] d         depth for printing    | e              exit Prolog\nf                 make goal fail        | [depth] g      backtrace (-N from top)\nh (?)             help                  | i              ignore current goal\nl                 leap to spy point     | L              list current goal\n[level] r         retry goal [at level] | s              skip over\n[level] S         save goal [at level]  | u              up (complete goal)\np                 print goals           | w              (quoted) write goals\nm                 exception details     | C              toggle show context\n   Call: (13) p(_N) ?    Call: (14) q(_N) ?    Exit: (14) q(1) ?    Call: (14) r(1) ?    Fail: (14) r(1) ?    Redo: (14) q(_N) ?    Exit: (14) q(2) ?    Call: (14) r(2) ?    Exit: (14) r(2) ?    Exit: (13) p(2) ? '
    'test/library/test_s13oddtop_7_swipl.out:325 unwind_message text(['\''Execution Abo''rted'\''],"ERROR: [Thread main] Execution Abo''rted\n")'
    'test/library/test_s13oddtop_7_swipl.out:648 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[foo]],"ERROR: [Thread main] Abo''rt: closed stream foo\n")'
    'test/library/test_s13oddtop_7_swipl.out:649 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[3]],"ERROR: [Thread main] Abo''rt: closed stream 3\n")'
    'test/library/test_s13oddtop_7_swipl.out:650 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[A]],"ERROR: [Thread main] Abo''rt: closed stream _N\n")'
    'test/library/test_s13oddtop_7_swipl.out:651 prolog_message text(['\''Abo''rt: closed stream ~p'\''-[f(A,A,'\''B'\'')]],"ERROR: [Thread main] Abo''rt: closed stream f(_N,_N,'\''B'\'')\n")'
    # the built-in that ends a run, in the table of all built-ins and in the list of calls left out (the owner's yes, 30 December)
    'test/library/s13oddargs_preds.pl:pred(331,abo''rt,0).'
    'test/library/s13oddargs_rows.pl:skip(abo''rt, unwinds_the_program).'
    # the C function that ends swipl there, in a comment (the owner's yes, 30 December)
    'test/core_lang/test_s13state_swipl.jl:            @test gd.halt_exited == [134]           # swipl: a fatal error, abo''rt()'
    # library(prolog_source)'s exported path_seg''ments_atom/2: rows and swipl's answers
    'test/library/s13good2_data_17.pl:row((path_seg''ments_atom(P, '\''a/b/c'\''), true), P).'
    'test/library/s13good2_data_17.pl:row((path_seg''ments_atom(a/b/c, A)), A).'
    'test/library/s13good2_data_17.pl:row((path_seg''ments_atom(library(a/b), A)), A).'
    'test/library/test_s13good2_17_swipl.out:58 path_seg''ments_atom/2 sols([a/b/c-det],"")'
    'test/library/test_s13good2_17_swipl.out:59 path_seg''ments_atom/2 sols(['\''a/b/c'\''-det],"")'
    'test/library/test_s13good2_17_swipl.out:60 path_seg''ments_atom/2 ex(type_error(file_path,library(a/b)))'
    # xpce's own names in the recorded answers of the reference with xpce (path.c, menu.c, self.c, variable.c), and one row of its analysis
    'packages/xpce/test/test_s13xrows_calls_2_swipl.out:c(path,call(g,seg''ment,ok))	path-g-seg''ment-ok-false'
    'packages/xpce/test/test_s13xrows_calls_2_swipl.out:c(path,call(g,seg''ment,few))	path-g-seg''ment-few-false'
    'packages/xpce/test/test_s13xrows_reflect_3_swipl.out:r(menu,classvar(seg''ment_background))	classvar(menu,seg''ment_background,type(colour),default(obj(string,ui_button_background)))'
    'packages/xpce/test/test_s13xrows_reflect_3_swipl.out:r(menu,classvar(seg''ment_border))	classvar(menu,seg''ment_border,type(colour),default(obj(string,ui_separator)))'
    'packages/xpce/test/test_s13xrows_reflect_3_swipl.out:r(menu,classvar(seg''ment_pressed))	classvar(menu,seg''ment_pressed,type(colour),default(obj(string,ui_button_pressed)))'
    'packages/xpce/test/test_s13xrows_reflect_4_swipl.out:r(path,get(seg''ment))	get(path,seg''ment,['\''point|event'\'','\''[0..]'\''],returns(point))'
    'packages/xpce/test/test_s13xrows_reflect_4_swipl.out:r(pce,send(cra''sh))	send(pce,cra''sh,[])'
    'packages/xpce/test/test_s13xrows_reflect_5_swipl.out:r(var,var('\''_global_value'\''))	var(var,'\''_global_value'\'',type(any),access(get),init(@(nil)),group(abo''rt))'
    'test/static_analysis_xpce.jl:_row(XP.cra''shPce, Tuple{XP.Pce})'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:247, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:    exclude(unknown_field(MessageType), Seg''ments, KnownSeg''ments),'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:248, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:    maplist(seg''ment_to_term(MessageType, MaxDepth), KnownSeg''ments, MsgFields),'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1330, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:    wire_repeat(Declared, Type, Seg''ment, RepeatOptional),'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1340, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:        exclude(unknown_field(ContextType), MsgSeg''ments, KnownSeg''ments),'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1341, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:        maplist(seg''ment_to_term(ContextType, Depth1), KnownSeg''ments, MsgFields),'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1351, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:unknown_field(_ContextType, _Seg''ment) :-'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1354, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:unknown_field(ContextType, Seg''ment) :-'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1328, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:    seg''ment_type_tag(Seg''ment, _, Tag),'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1366, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:wire_repeat(norepeat, _Type, _Seg''ment, RepeatOptional) =>'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1368, upstream's line (packages-protobufs 819dab8/545dae3)
    'packages/protobufs/protobufs.pl:wire_repeat(Declared, Type, Seg''ment, RepeatOptional) =>'
    # S13PKGFIXP: packages/protobufs/protobufs.pl:1371, upstream's line (packages-protobufs 819dab8/545dae3)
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
    # the C's own names: xpce's function r_3d_seg''ments (sdldraw.c) in a test, and the seg''mented stack (pl-segstack.h) that pl-read.c uses, in a comment of ours
    'packages/xpce/test/test_sdldraw.jl:        lit = drawing(() -> X.r_3d_seg''ments(2, s, elevation(1), 1))'
    'src/pl-read.jl:    # ORIGINAL: the locals of `complex_term` (upstream'\''s are on the C stack and its seg''mented stack), kept with the read data'
)
# WHOLE FILES OUTSIDE packages/ (the same word): `<blob id> <path>`, a file of the vendored library that is upstream's own, byte for byte.
# One changed byte is another blob id, and the file is read again. Rows "BLOB-*".
D0164_BLOBS=(
    # swipl-devel af9e2e7e library/sandbox.pl (its lines 1255 and 1256)
    '160b372174aff17a9a7a0bae98f5d3357097ed65 vendor/swipl-devel/library/sandbox.pl'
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
#   - the pin and its SHA-256 are one line of D0164_LIST_SHA256 (a change of the list is a reviewed change to THIS file, as a token is),
#   - its first line names the commit of the pin (a new pin needs a new list), and
#   - every line is well formed and lies under packages/, no path comes twice;
# otherwise no file is exempt and every added line is read. That the list IS upstream's tree is proved where there is an
# upstream checkout: tools/vendor_packages.sh check (run by tools/test_dterm.sh) and test/test_vendored_packages.jl.
# A list line with a second path (audit D-1674 item 1) is a file that lies at another path here: its entry is (blob id, the
# second path). That row gives nothing to any other path, upstream's path on the same line included.
# A SECOND LIST (audit D-1697 item 1), read by the same reader under the same rules: tools/swipl_test_blobs.txt names, one by
# one, upstream's own test files at the pinned commit, unchanged, whose text holds the terms. Its rows go from tests/ to
# vendor/swipl-devel/tests/, its commit is the one vendor/swipl-devel/PIN names, and it has a SHA-256 of its own. It is written and
# checked by tools/vendor_swipl.sh (scan-list, scan-check); tools/test_dterm.sh holds it to the vendored files. Each list stands
# alone: one that is not usable exempts nothing and does not touch the other.
D0164_LIST="$(cd "${BASH_SOURCE[0]%/*}" 2> /dev/null && pwd)/../package_blobs.txt"
# The pin is the commit the vendored files were copied from: vendor/swipl-devel/PIN; tools/SWIPL_VERSION only in a tree without that file.
D0164_PIN="${D0164_LIST%/*}/../vendor/swipl-devel/PIN"
[ -e "$D0164_PIN" ] || D0164_PIN="${D0164_LIST%/*}/SWIPL_VERSION"
# The reviewed lists, one a line: `<pin> <SHA-256 of the list>`. A list counts only under the pin of its own line, so the list of one
# tree is nothing in a tree of the other pin. Each was written by tools/vendor_packages.sh: upstream's blobs, nothing else.
#   10.1.20 (920 files, with websocket.pl and tipc_broadcast.pl 922); 11.1.0: the same 922 paths; 11.1.0 with packages/xpce: 1815 files
D0164_LIST_SHA256='18168e629eab641c3ff5ff6359db5855a0128c96 8a3ff55ef4e2881227e2389eed131f859a05f2af5cce3248adcab56b746ce1a7
af9e2e7ed0be4e80d2b60b70bb09e91fa087d116 37f1840fbbd7372d4e07f8d43b0597c989ebc215b6d78946c42a1e7d1e8a077d
af9e2e7ed0be4e80d2b60b70bb09e91fa087d116 7dfe50019eb20474054ad0d544bed4d62c525b4f4e789b7a9b6ea4a9bbc167a7
af9e2e7ed0be4e80d2b60b70bb09e91fa087d116 2db1aed0e52be06d159f4e2e533fcffe60c00b9a3349891788e784d2fcc4718f
af9e2e7ed0be4e80d2b60b70bb09e91fa087d116 b356516f82751e05da09686f121c42137406d2b3988dee1676a4c844a02647c7'
D0164_TESTS_LIST="${D0164_LIST%/*}/swipl_test_blobs.txt"
D0164_TESTS_PIN="${D0164_LIST%/*}/../vendor/swipl-devel/PIN"
D0164_TESTS_LIST_SHA256='b0258597067287526ac688e292d3075727374eca5b18efdfaab97ffe4e491af0'
# stdin: a list; stdout: `<blob id><TAB><path here>` of each entry, only when the whole list is well formed: upstream's path below
# `from`, the path here below `to`
D0164_LIST_AWK='
NR == 1 { if (index($0, "# SWI-Prolog/swipl-devel " pin " ") != 1) { bad = 1; exit }; next }
/^#/ { next }
{
    n = split($0, f, "\t")
    if (n < 2 || n > 3 || !match($0, /^100(644|755) blob [0-9a-f]+\t/) || RLENGTH != 53) { bad = 1; exit }
    here = f[n]
    if (index(f[2], from) != 1 || index(here, to) != 1 || here in seen) { bad = 1; exit }
    seen[here] = 1
    out[++k] = substr($0, 13, 40) "\t" here
}
END { if (bad || !k) exit 1; for (i = 1; i <= k; i++) print out[i] }'
# d0164_list LIST PIN-FILE SHA256 FROM TO — print the entries of one list, or nothing, a reason on stderr and status 1
d0164_list() {
    local text sum pin
    text="$(cat "$1" 2> /dev/null)" && [ -n "$text" ] &&
        sum="$(printf '%s\n' "$text" | sha256sum 2> /dev/null)" && sum="${sum%% *}" && [ "${#sum}" = 64 ] &&
        pin="$(sed -n 's/^commit: \([0-9a-f]*\)$/\1/p' "$2" 2> /dev/null)" && [ "${#pin}" = 40 ] &&
        { [ "$3" = "$sum" ] || [[ $'\n'"$3"$'\n' == *$'\n'"$pin $sum"$'\n'* ]]; } &&
        printf '%s\n' "$text" | LC_ALL=C awk -v pin="$pin" -v from="$4" -v to="$5" "$D0164_LIST_AWK" && return 0
    echo "dterm: tools/${1##*/} is missing, unreadable, not the reviewed list or not the pin's: no file of it counts as upstream's copy" >&2
    return 1
}
# d0164_upstream, d0164_upstream_tests — the entries of the packages' list and of the test files' list
d0164_upstream() { d0164_list "$D0164_LIST" "$D0164_PIN" "$D0164_LIST_SHA256" packages/ packages/; }
d0164_upstream_tests() { d0164_list "$D0164_TESTS_LIST" "$D0164_TESTS_PIN" "$D0164_TESTS_LIST_SHA256" tests/ vendor/swipl-devel/tests/; }

# d0164_added — stdin: a `git diff --full-index`; stdout: its added lines (every `+` line inside a hunk). The callers feed this to
# d0164_filter. EXEMPT from the joined-pieces rule, by exact path and nothing wider: tools/githooks/dterm.sh and
# tools/test_dterm.sh, which are assembled from pieces on purpose so that they do not match their own grep. Their
# added lines are still grepped for the plain terms: they are only tagged with \035, which d0164_join reads.
# A file of the two lists above is skipped when the diff says so with certainty: a `diff --git` section whose `index` line
# carries the FULL new blob id (the callers pass --full-index) and whose `+++ b/<path>` is that entry's path. A rename, a
# copy, a rewrite, a binary section, a quoted path or an abbreviated id is never matched, so its added lines are read.
# The number of skipped files goes to stderr.
# A failing awk yields the sentinel (a broken or missing awk also fails the probe of d0164_filter).
# awk's input is the entries (one of D0164_PATH_LINES starts with the byte \037), one line \034, then the diff.
D0164_ADDED_AWK='
function unkey(s, t,   out, i, a, b) {  # s without each occurrence of t that stands as a whole token
    out = ""
    while ((i = index(s, t)) > 0) {
        a = (i > 1) ? substr(s, i - 1, 1) : substr(out, length(out), 1)
        b = substr(s, i + length(t), 1)
        if (a ~ /[A-Za-z0-9_]/ || b ~ /[A-Za-z0-9_]/) { out = out substr(s, 1, i); s = substr(s, i + 1) }
        else { out = out substr(s, 1, i - 1); s = substr(s, i + length(t)) }
    }
    return out s
}
!started {
    if ($0 == "\034") started = 1
    else if (substr($0, 1, 1) == "\036") { if (split(substr($0, 2), k, "\t") == 4) keyed[k[1] "\t" k[2] "\t" k[3]] = k[4] }
    else if (substr($0, 1, 1) == "\037") whole[substr($0, 2)] = 1
    else own[$0] = 1
    next
}
/^diff --/ { hunk = 0; exempt = 0; listed = 0; blob = ""; key = ""; at = ""; plain = ($0 ~ /^diff --git /); next }
!hunk && /^index / { n = split($2, id, /\.\./); blob = (n == 2 && length(id[2]) == 40) ? id[2] : ""; next }
!hunk && /^(similarity |dissimilarity |rename |copy |Binary files |GIT binary patch)/ { plain = 0; next }
!hunk && /^\+\+\+ / {
    exempt = ($0 == "+++ b/tools/githooks/dterm.sh" || $0 == "+++ b/tools/test_dterm.sh")
    listed = (plain && blob != "" && substr($0, 1, 6) == "+++ b/" && ((blob "\t" substr($0, 7)) in own))
    skipped += listed
    key = (plain && blob != "" && substr($0, 1, 6) == "+++ b/") ? blob "\t" substr($0, 7) : ""
    at = (substr($0, 1, 6) == "+++ b/") ? substr($0, 7) ":" : ""
    next
}
/^@@/ { hunk = 1; ln = match($0, / \+[0-9]+/) ? substr($0, RSTART + 2, RLENGTH - 2) - 1 : 0; next }
hunk && /^[+ ]/ { ln++ }
hunk && /^\+/ && !listed && at != "" && ((at substr($0, 2)) in whole) { lines++; next }
hunk && /^\+/ && !listed {
    line = $0
    if (key != "" && ((key "\t" ln) in keyed)) line = "+" unkey(substr($0, 2), keyed[key "\t" ln])
    print (exempt ? "\035" : "") line
}
END {
    if (!started) exit 1
    if (skipped) print "dterm: " skipped " file(s) not read: each is upstream\047s own blob at its listed path (tools/package_blobs.txt, tools/swipl_test_blobs.txt)" > "/dev/stderr"
    if (lines) print "dterm: " lines " line(s) not read: each is an entry of D0164_PATH_LINES at its path" > "/dev/stderr"
}'
d0164_added() {
    local own tests st
    own="$(d0164_upstream)" || own=""
    tests="$(d0164_upstream_tests)" || tests=""
    { [ -z "$own" ] || printf '%s\n' "$own"; [ -z "$tests" ] || printf '%s\n' "$tests"; printf '%s\n' "${D0164_BLOBS[@]/ /$'\t'}"; printf '\036%s\n' "${D0164_LINES[@]}"; printf '\037%s\n' "${D0164_PATH_LINES[@]}"; printf '\034\n'; cat; } | LC_ALL=C awk "$D0164_ADDED_AWK"
    st="${PIPESTATUS[*]}"
    [ "$st" = "0 0" ] || printf '%s\n' "$D0164_SENTINEL"
}

# d0164_prog — print the sed program for D0164_ALLOW (nothing, and a non-zero status, when sed fails)
d0164_prog() {
    local t esc all named want n=0 prog=":a;$D0164_GUARD"
    # one sed for all entries (an entry holds no newline byte); a sed that loses or blanks a line fails here
    named="$(d0164_named)"
    want=${#D0164_ALLOW[@]}
    while IFS= read -r t; do [ -z "$t" ] || want=$((want + 1)); done <<< "$named"
    all="$({ printf '%s\n' "${D0164_ALLOW[@]}"; [ -z "$named" ] || printf '%s\n' "$named"; } | sed 's/[][\.*^$(){}?+|/]/\\&/g')" || return 1
    while IFS= read -r esc; do
        [ -n "$esc" ] || return 1
        prog+=";s/(^|[^A-Za-z0-9_])${esc}([^A-Za-z0-9_]|\$)/\\1\\2/g"
        n=$((n + 1))
    done <<< "$all"
    [ "$n" = "$want" ] || return 1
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
