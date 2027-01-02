# ORIGINAL: S13XRGX3's mutant list - a test tool with no twin in swipl-devel.
# xpce's regular expression engine (packages/xpce/src/rgx, wip/s13-xprgx). Format: tools/mutate_drive.py's. Every `old`
# occurs exactly once in its file (counted with python3 -I); nothing was run: the verdicts are the battery's. The engine is
# not part of the LogicKernel module, so its own test is the only file that reads it.
# Not mutated: the `ISERR(v) && return v.err` after newdfa (no expression was found whose search runs out of state sets) and
# the branches for collating elements of more than one character (nmcces is 0, as in upstream).
# Left out as equivalent, only the cost differs: the shortcut of newsub for a color of one character, the choice of the end
# in unempty.
TARGETS = ["packages/xpce/test/test_rgx.jl"]
_R = "packages/xpce/src/rgx/"


def _m(n, what, name, old, new, **more):
    return dict(id="XRGX-%d %s" % (n, what), file=_R + name, old=old, new=new, targets=TARGETS, **more)


MUTANTS = [
    _m(1, "a match needs no flags check for REG_EXPECT (KILL: 16 without details)", "regexec.jl",
       "    g.cflags & REG_EXPECT != 0 && details === nothing && return REG_INVARG\n", ""),
    _m(2, "the width of the characters is not checked (KILL: 17, REG_MIXED)", "regexec.jl",
       "    re.re_csize != sizeof(C) && return REG_MIXED\n", ""),
    _m(3, "REG_NOSUB does not clear nmatch (KILL: the row whose entries stay -9)", "regexec.jl",
       "    g.cflags & REG_NOSUB == 0 || (nmatch = 0)       # override client\n", ""),
    _m(4, "the first match is not looked for in the shorter way (KILL: a+?, .*?b)", "regexec.jl",
       "    shorter = (v.g.tree::subre).flags & SHORTER != 0\n", "    shorter = false\n"),
    _m(5, "the extension starts at the end always (KILL: the REG_EXPECT rows)", "regexec.jl",
       "        so = cold != NOPTR ? OFF(v, cold) : OFF(v, v.stop)\n", "        so = OFF(v, v.stop)\n"),
    _m(6, "a repeated back reference may exceed its maximum (KILL: (a)\\1{2,3} on six a)", "regexec.jl",
       "    while p <= stop && (i < max || max == INFINITY)\n", "    while p <= stop\n",
       equivalent="regexec.jl cbrdissect tests the range again after the loop (`min <= i && (i <= max || max == INFINITY)`), "
                  "as regexec.c does: counting past max ends in the same REG_NOMATCH; only the cost differs"),
    _m(7, "a back reference ignores its minimum (KILL: (a)\\1{2,3}, random rows)", "regexec.jl",
       "    min <= i && (i <= max || max == INFINITY) && return REG_OKAY\n", "    return REG_OKAY\n"),
    _m(8, "case is not ignored in a back reference (KILL: (A)\\1 with REG_ICASE)", "regexec.jl",
       "        c1 != c2 && towlower(c1) != towlower(c2) && return 1\n", "        c1 != c2 && return 1\n"),
    _m(9, "an alternative that failed is tried again (KILL: ((a)\\2|b)+ and the random rows)", "regexec.jl",
       "    v.mem[t.retry + 1] = TRIED\n    return caltdissect(v, t.right, begin_, end_)\nend",
       "    return REG_NOMATCH\nend"),
    _m(10, "the retry memory of the left part is not cleared (KILL: random rows with a back reference)", "regexec.jl",
       "        mid = longest(v, d, begin_, mid - 1, nothing)\n        mid == NOPTR && return REG_NOMATCH          # failed to find a new one\n"
       "        v.mem[t.retry + 1] = (mid - begin_) + 1\n        zapmem(v, left)\n",
       "        mid = longest(v, d, begin_, mid - 1, nothing)\n        mid == NOPTR && return REG_NOMATCH          # failed to find a new one\n"
       "        v.mem[t.retry + 1] = (mid - begin_) + 1\n"),
    _m(11, "REG_NOTEOL is not seen by the longest match (KILL: a$ with REG_NOTEOL)", "rege_dfa.jl",
       "        hitstopp === nothing || (hitstopp[] = true)\n        co = d.cnfa.eos[v.eflags & REG_NOTEOL != 0 ? 1 : 2]\n",
       "        hitstopp === nothing || (hitstopp[] = true)\n        co = d.cnfa.eos[2]\n"),
    _m(12, "no state set is left for reuse in time (KILL: the REG_SMALL rows)", "rege_dfa.jl",
       "        ancient = cp - d.nssets * 2 ÷ 3\n", "        ancient = start\n"),
    _m(13, "a state set given away does not leave its match behind (KILL: the REG_SMALL rows)", "rege_dfa.jl",
       "        d.lastpost = ss.lastseen\n", "        nothing\n"),
    _m(14, "a negative lookahead is a positive one (KILL: (?!a).)", "rege_dfa.jl",
       "    return sub.subno != 0 ? end_ != NOPTR : end_ == NOPTR\n", "    return end_ != NOPTR\n"),
    _m(15, "REG_QUOTE goes with every other flag (KILL: 16 for REG_QUOTE | REG_EXTENDED)", "regcomp.jl",
       "        flags & (REG_ADVANCED | REG_EXPANDED | REG_NEWLINE) != 0 &&\n        return REG_INVARG\n",
       "        flags & REG_NEWLINE != 0 &&\n        return REG_INVARG\n"),
    _m(16, "an unbalanced ) is legal always (KILL: `a)` answers 8)", "regcomp.jl",
       "        if v.cflags & REG_ADVANCED != REG_EXTENDED\n", "        if false\n"),
    _m(17, "REG_BOSONLY is not read (KILL: b on ab)", "regcomp.jl",
       "    if stopper == EOS && !partial && v.cflags & REG_BOSONLY != 0\n", "    if false\n"),
    _m(18, "x{m,n} with m > n is taken (KILL: a{2,1} answers 10)", "regcomp.jl",
       "            if m > n\n", "            if false\n"),
    _m(19, "the maximum of a bound is not checked (KILL: a{256} answers 10)", "regcomp.jl",
       "    if SEE(v, DIGIT) || n > DUPMAX\n", "    if SEE(v, DIGIT)\n"),
    _m(20, "x{1,n} repeats once too often (KILL: a{1,3} on aaaa)", "regcomp.jl",
       "        repeat(v, lp, s, 1, n - 1)\n", "        repeat(v, lp, s, 1, n)\n"),
    _m(21, "a messy atom loses its bypass (KILL: (a)? and random rows)", "regcomp.jl",
       "        EMPTYARC(v, s2, aend)                       # the bypass\n", ""),
    _m(22, "a complemented bracket ignores REG_NLSTOP (KILL: [^a]+ over a newline)", "regcomp.jl",
       "    v.cflags & REG_NLSTOP == 0 || newarc(v.nfa, PLAIN, v.nlcolor, left, right)\n", ""),
    _m(23, "the parent's arcs do not get the subcolor (KILL: nearly every row)", "regc_color.jl",
       "                newarc(nfa, a.type, sco, a.from, a.to)\n                a = a.colorchain\n", "                a = a.colorchain\n"),
    _m(24, "\\W is \\w (KILL: \\W+)", "regc_lex.jl",
       'backW(::Type{C}) where {C} = CHRS(C, "[^[:alnum:]_]")', 'backW(::Type{C}) where {C} = CHRS(C, "[[:alnum:]_]")'),
    _m(25, "an unknown code has the text of a known one (KILL: 14, -1, -2)", "regerror.jl",
       'msg = "*** unknown regex error code 0x$(string(errcode % UInt32; base=16)) ***"', "msg = r.explain"),
    _m(26, "the text of an error is cut one byte early (KILL: size 7, 15)", "regerror.jl",
       "        n = min(len - 1, errbuf_size - 1)           # truncate to fit\n", "        n = min(len - 1, max(errbuf_size - 2, 0))\n"),
    _m(27, "a freed regex keeps its number (KILL: exec after the free answers 16)", "regcomp.jl",
       "    re.re_magic = 0                                 # invalidate RE\n", ""),
]
