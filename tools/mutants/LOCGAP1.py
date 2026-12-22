# ORIGINAL: LOCGAP1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/LOCGAP1.py - the mutation battery of the six constructs LOCGAP1 wrote: pl-read.c `need_unlock`, `unlock` (as
# `unlock_atom`) and `static_assert` (src/pl-read.jl), pl-os.c `growEnviron`, `setEntry` and `Sread_terminal` (src/os/pl-os.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_locgap1.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the six functions have no caller in the kernel (the non-setenv branch of the environment, the read function
# of a terminal that `ResetTty` would install, the lock of the atom scanner), so the only test that reaches them is the LOCGAP1 file.
# The `read_data` struct (a new `locked` field, passed by `init_read_data`) is built by every read, so the pl-read.jl rows
# also run the reader's own files and the stream readers (READERS, as READ1's list).
# NOT MUTATED: the 13 pairs of `CTYPE_FLAGS_IN_SYNC` (a pair that differs stops the load: the verdict of the battery is "noload",
# not a kill; the pin of the 13 values and `CTYPE_FLAGS_IN_SYNC === true` are the test's rows); the loops of the file (none of the six
# has one that a row could mutate).
T = ["test/core_lang/test_locgap1.jl"]
READERS = T + [
    "test/core_lang/test_read1_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_lang/test_read_dict_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
    "test/core_text/test_syntax.jl",
]
TARGETS = READERS                              # the baseline's (mutate_ci.py plan reads TARGETS): the union
R = "src/pl-read.jl"
O = "src/os/pl-os.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


def r(i, old, new, equivalent=None):
    return m(i, R, old, new, READERS, equivalent)


def o(i, old, new, equivalent=None):
    return m(i, O, old, new, T, equivalent)


# the sites (pl-read.jl)
NU_ASSIGN = "    rd.locked = a\n    return nothing\n"
UL_IF = "    if rd.locked === a\n        rd.locked = nothing\n        PL_unregister_atom(rd.ld, a)\n"
CT_AND = "PL_CTYPE_ALNUM == UC_ALNUM && PL_CTYPE_ALPHA == UC_ALPHA &&"
CT_ASSERT = '@assert CTYPE_FLAGS_IN_SYNC "PL_CTYPE_* out of sync with UC_* (pl-umap.jl)"\n'

# the sites (pl-os.jl: growEnviron)
GE_RESET = "        st.size = -1\n        return e\n"
GE_FIRST_SIZE = "        st.size = (st.filled + 10 + amount + 31) & ~31  # ROUND(filled+10+amount, 32)\n"
GE_FIRST_N = "        n = something(findfirst(isnothing, e), length(e) + 1) - 1   # for(e1=e, filled=0; *e1; e1++, filled++)\n"
GE_FIRST_COPY = "        env[1:n] = e[1:n]\n        st.filled += amount\n        return env\n"
GE_LATER_COPY = "        env[1:n] = e[1:n]\n        return env\n    end\n"
GE_LATER_IF = "    st.filled += amount\n    if st.filled + 1 > st.size\n"
GE_GROW = "        st.size += 32\n"
GE_END = "    return e\nend\n\n# PORT: pl-os.c setEntry\n"

# the sites (pl-os.jl: Sread_terminal)
ST_IF_SINPUT = "    if isSinput(s)                                      # Sinput->handle == handle\n"
ST_PROMPT_IF = "        if ld.prompt_next && (s.flags & SIO_RAW) == 0 && (s.flags & SIO_ISATTY) != 0\n"
ST_PROMPT = "            PL_write_prompt(gd, ld, true)\n"
ST_FLUSH_IF = "        elseif uo !== nothing && (uo.flags & SIO_ISATTY) != 0\n"
ST_FLUSH = "            Sflush(uo)\n"
ST_DISPATCH = "        if !PL_dispatch(s, PL_DISPATCH_WAIT)\n"
ST_RESTORE_FAIL = "            ld.read_source = oldsrc                     # (Sset_exception(Sinput, PL_exception(0)): see above)\n"
ST_RETURN_FAIL = "            return -1\n        end\n        rc = S_read_wrapped"
ST_READ = "        rc = S_read_wrapped(s, mem, from, size)         # (*GD->os.org_terminal.read)(handle, buf, size)\n"
ST_READ_ELSE = "        rc = S_read_wrapped(s, mem, from, size)\n    end\n\n    return rc\n"
ST_EOF_IF = "        if rc == 0                                      # end-of-file\n"
ST_SAME = "            if s === ui\n"
ST_CLEAR = "                Sclearerr(ui)\n                ld.prompt_next = true\n"
ST_NL = "        elseif rc > 0 && mem[from + rc - 1] == UInt8('\\n')\n            ld.prompt_next = true\n        end\n"
ST_RESTORE = "        ld.read_source = oldsrc\n    else\n"
ST_COPY = "        IOPOS(oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state)\n"

UNREACHABLE = (
    "src/os/pl-os.jl:Sread_terminal (the dispatch failure arm): `PL_dispatch` (src/pl-fli.jl:2982, no hook form) is true for "
    "`PL_DISPATCH_WAIT`, so the arm cannot run; no test can reach it"
)

MUTANTS = [
    # ── need_unlock / unlock_atom (pl-read.jl) ────────────────────────────────────────────────────────────────────────────
    r("LOCGAP1-need-unlock-no-record (KILL need_unlock and unlock: the lock field)",
      NU_ASSIGN, "    return nothing\n"),
    r("LOCGAP1-need-unlock-records-none (KILL need_unlock: the lock field)",
      NU_ASSIGN, "    rd.locked = nothing\n    return nothing\n"),
    r("LOCGAP1-need-unlock-first-only (KILL need_unlock: a second lock replaces the first)",
      NU_ASSIGN, "    rd.locked === nothing && (rd.locked = a)\n    return nothing\n"),
    r("LOCGAP1-need-unlock-returns-rd (KILL need_unlock: `=== nothing`, and the ::Nothing return type)",
      NU_ASSIGN, "    rd.locked = a\n    return rd\n"),
    r("LOCGAP1-unlock-always (KILL unlock: another atom leaves the lock)",
      "    if rd.locked === a\n", "    if true\n"),
    r("LOCGAP1-unlock-never (KILL unlock: the locked atom is released)",
      "    if rd.locked === a\n", "    if false\n"),
    r("LOCGAP1-unlock-other-atom (KILL unlock: only the locked atom is released)",
      "    if rd.locked === a\n", "    if rd.locked !== a\n"),
    r("LOCGAP1-unlock-field-kept (KILL unlock: the field is cleared before the refusal)",
      UL_IF, "    if rd.locked === a\n        PL_unregister_atom(rd.ld, a)\n"),
    r("LOCGAP1-unlock-field-set-to-atom (KILL unlock: the field is cleared before the refusal)",
      UL_IF, "    if rd.locked === a\n        rd.locked = a\n        PL_unregister_atom(rd.ld, a)\n"),
    r("LOCGAP1-unlock-no-unregister (KILL unlock: the named refusal of PL_unregister_atom)",
      UL_IF, "    if rd.locked === a\n        rd.locked = nothing\n"),
    r("LOCGAP1-unlock-returns-rd (KILL unlock: `=== nothing`)",
      "        PL_unregister_atom(rd.ld, a)\n    end\n    return nothing\n",
      "        PL_unregister_atom(rd.ld, a)\n    end\n    return rd\n"),
    # ── static_assert (pl-read.jl): the guard is true by construction, so no mutant of it is observable ───────────────────
    r("LOCGAP1-ctype-or (EQUIVALENT: every pair holds)",
      CT_AND, "PL_CTYPE_ALNUM == UC_ALNUM || PL_CTYPE_ALPHA == UC_ALPHA &&",
      equivalent="src/pl-read.jl:96-104 (CTYPE_FLAGS_IN_SYNC): all 13 pairs hold, so `||` for `&&` still gives true; a difference shows only when a pair is out of sync, which stops the load (a 'noload' verdict, not a test failure)"),
    r("LOCGAP1-ctype-assert-removed (EQUIVALENT: the guard only fails when a pair differs)",
      CT_ASSERT, "",
      equivalent="src/pl-read.jl:105 (@assert CTYPE_FLAGS_IN_SYNC): the constant is true, so the assertion never fires; the removed guard shows only when a pair differs, which a test cannot stage at run time (the pairs are constants)"),
    # ── EnvironGrowState and growEnviron (pl-os.jl) ───────────────────────────────────────────────────────────────────────
    o("LOCGAP1-state-size-zero (KILL growEnviron: the fresh state)",
      "    EnvironGrowState() = new(0, -1)\n", "    EnvironGrowState() = new(0, 0)\n"),
    o("LOCGAP1-state-filled-one (KILL growEnviron: the fresh state)",
      "    EnvironGrowState() = new(0, -1)\n", "    EnvironGrowState() = new(1, -1)\n"),
    o("LOCGAP1-grow-reset-inverted (KILL growEnviron: the reset)",
      "    if amount == 0                                      # reset after a dump\n",
      "    if amount != 0                                      # reset after a dump\n"),
    o("LOCGAP1-grow-reset-size-zero (KILL growEnviron: the reset)",
      GE_RESET, "        st.size = 0\n        return e\n"),
    o("LOCGAP1-grow-reset-size-kept (KILL growEnviron: the reset)",
      GE_RESET, "        return e\n"),
    o("LOCGAP1-grow-reset-copies (KILL growEnviron: the reset returns the same array)",
      GE_RESET, "        st.size = -1\n        return copy(e)\n"),
    o("LOCGAP1-grow-first-inverted (KILL growEnviron: the first grow and the grow inside the size)",
      "    if st.size < 0\n", "    if st.size > 0\n"),
    o("LOCGAP1-grow-first-n-off-by-one (KILL growEnviron: the entries counted, an array without its end)",
      GE_FIRST_N, GE_FIRST_N.replace("length(e) + 1) - 1", "length(e)) - 1")),
    o("LOCGAP1-grow-first-n-counts-end (KILL growEnviron: filled of the first grow)",
      GE_FIRST_N, GE_FIRST_N.replace("length(e) + 1) - 1", "length(e) + 1)")),
    o("LOCGAP1-grow-first-filled-plus-one (KILL growEnviron: filled of the first grow)",
      "        st.filled = n\n", "        st.filled = n + 1\n"),
    o("LOCGAP1-grow-first-round-up-32 (KILL growEnviron: ROUND(filled+10+amount, 32) at a multiple of 32)",
      GE_FIRST_SIZE, GE_FIRST_SIZE.replace("+ 31)", "+ 32)")),
    o("LOCGAP1-grow-first-round-mask-15 (KILL growEnviron: ROUND to 32)",
      GE_FIRST_SIZE, GE_FIRST_SIZE.replace("& ~31", "& ~15")),
    o("LOCGAP1-grow-first-slack-nine (KILL growEnviron: the ten slots)",
      GE_FIRST_SIZE, GE_FIRST_SIZE.replace("+ 10 +", "+ 9 +")),
    o("LOCGAP1-grow-first-slack-eleven (KILL growEnviron: the ten slots)",
      GE_FIRST_SIZE, GE_FIRST_SIZE.replace("+ 10 +", "+ 11 +")),
    o("LOCGAP1-grow-first-amount-fixed (KILL growEnviron: the amount counts)",
      GE_FIRST_SIZE, GE_FIRST_SIZE.replace("+ amount +", "+ 1 +")),
    o("LOCGAP1-grow-first-no-copy (KILL growEnviron: the entries are copied)",
      GE_FIRST_COPY, "        st.filled += amount\n        return env\n"),
    o("LOCGAP1-grow-first-copy-short (KILL growEnviron: every entry is copied)",
      GE_FIRST_COPY, "        env[1:(n - 1)] = e[1:(n - 1)]\n        st.filled += amount\n        return env\n"),
    o("LOCGAP1-grow-first-filled-not-added (KILL growEnviron: filled += amount)",
      GE_FIRST_COPY, "        env[1:n] = e[1:n]\n        return env\n"),
    o("LOCGAP1-grow-first-filled-plus-one-more (KILL growEnviron: filled += amount)",
      GE_FIRST_COPY, "        env[1:n] = e[1:n]\n        st.filled += amount + 1\n        return env\n"),
    o("LOCGAP1-grow-first-returns-e (KILL growEnviron: a new array on the first grow)",
      GE_FIRST_COPY, "        env[1:n] = e[1:n]\n        st.filled += amount\n        return e\n"),
    o("LOCGAP1-grow-first-array-small (KILL growEnviron: `size` slots)",
      "        env = EnvironArray(nothing, st.size)            # PL_malloc(size * sizeof(char *))\n",
      "        env = EnvironArray(nothing, st.size - 1)        # PL_malloc(size * sizeof(char *))\n"),
    o("LOCGAP1-grow-later-filled-not-added (KILL growEnviron: filled += amount of a later grow)",
      GE_LATER_IF, "    if st.filled + 1 > st.size\n"),
    o("LOCGAP1-grow-later-filled-subtracted (KILL growEnviron: filled += amount of a later grow)",
      GE_LATER_IF, "    st.filled -= amount\n    if st.filled + 1 > st.size\n"),
    o("LOCGAP1-grow-later-border-ge (KILL growEnviron: filled + 1 > size, the border)",
      GE_LATER_IF, "    st.filled += amount\n    if st.filled + 1 >= st.size\n"),
    o("LOCGAP1-grow-later-border-no-plus-one (KILL growEnviron: filled + 1 > size, the border)",
      GE_LATER_IF, "    st.filled += amount\n    if st.filled > st.size\n"),
    o("LOCGAP1-grow-later-border-lt (KILL growEnviron: the grow inside the size returns the same array)",
      GE_LATER_IF, "    st.filled += amount\n    if st.filled + 1 < st.size\n"),
    o("LOCGAP1-grow-later-size-31 (KILL growEnviron: size += 32)",
      GE_GROW, "        st.size += 31\n"),
    o("LOCGAP1-grow-later-size-33 (KILL growEnviron: size += 32)",
      GE_GROW, "        st.size += 33\n"),
    o("LOCGAP1-grow-later-size-kept (KILL growEnviron: size += 32)",
      GE_GROW, "        st.size += 0\n"),
    o("LOCGAP1-grow-later-no-copy (KILL growEnviron: the entries are copied on a later grow)",
      GE_LATER_COPY, "        return env\n    end\n"),
    o("LOCGAP1-grow-later-copy-short (KILL growEnviron: every entry is copied on a later grow)",
      GE_LATER_COPY, "        env[1:(n - 1)] = e[1:(n - 1)]\n        return env\n    end\n"),
    o("LOCGAP1-grow-later-returns-e (KILL growEnviron: a new array past the size)",
      GE_LATER_COPY, "        env[1:n] = e[1:n]\n        return e\n    end\n"),
    o("LOCGAP1-grow-later-array-small (KILL growEnviron: `size` slots)",
      "        env = EnvironArray(nothing, st.size)            # PL_realloc(e, size * sizeof(char *))\n",
      "        env = EnvironArray(nothing, st.size - 1)        # PL_realloc(e, size * sizeof(char *))\n"),
    o("LOCGAP1-grow-inside-copies (KILL growEnviron: the same array inside the size)",
      GE_END, "    return copy(e)\nend\n\n# PORT: pl-os.c setEntry\n"),
    # ── setEntry (pl-os.jl) ───────────────────────────────────────────────────────────────────────────────────────────────
    o("LOCGAP1-set-entry-no-equals (KILL setEntry: name=value)",
      '    e[i] = name * "=" * value\n', "    e[i] = name * value\n"),
    o("LOCGAP1-set-entry-value-first (KILL setEntry: name=value)",
      '    e[i] = name * "=" * value\n', '    e[i] = value * "=" * name\n'),
    o("LOCGAP1-set-entry-name-twice (KILL setEntry: name=value)",
      '    e[i] = name * "=" * value\n', '    e[i] = name * "=" * name\n'),
    o("LOCGAP1-set-entry-next-slot (KILL setEntry: slot i)",
      '    e[i] = name * "=" * value\n', '    e[i + 1] = name * "=" * value\n'),
    o("LOCGAP1-set-entry-no-write (KILL setEntry: slot i)",
      '    e[i] = name * "=" * value\n', "    e[i] = e[i]\n"),
    o("LOCGAP1-set-entry-returns-e (KILL setEntry: `=== nothing`, and the ::Nothing return type)",
      '    e[i] = name * "=" * value\n    return nothing\n', '    e[i] = name * "=" * value\n    return e\n'),
    # ── Sread_terminal (pl-os.jl) ─────────────────────────────────────────────────────────────────────────────────────────
    o("LOCGAP1-term-always-sinput (KILL Sread_terminal: a stream that is not the standard input)",
      ST_IF_SINPUT, "    if true\n"),
    o("LOCGAP1-term-never-sinput (KILL Sread_terminal: the prompt arm)",
      ST_IF_SINPUT, "    if false\n"),
    o("LOCGAP1-term-prompt-not-armed (KILL Sread_terminal: the prompt arm, the flush arm)",
      ST_PROMPT_IF, ST_PROMPT_IF.replace("ld.prompt_next &&", "true &&")),
    o("LOCGAP1-term-prompt-raw (KILL Sread_terminal: the raw tty)",
      ST_PROMPT_IF, ST_PROMPT_IF.replace("(s.flags & SIO_RAW) == 0", "(s.flags & SIO_RAW) != 0")),
    o("LOCGAP1-term-prompt-raw-ignored (KILL Sread_terminal: the raw tty)",
      ST_PROMPT_IF, ST_PROMPT_IF.replace(" && (s.flags & SIO_RAW) == 0", "")),
    o("LOCGAP1-term-prompt-no-tty-needed (KILL Sread_terminal: the input is no tty)",
      ST_PROMPT_IF, ST_PROMPT_IF.replace(" && (s.flags & SIO_ISATTY) != 0", "")),
    o("LOCGAP1-term-prompt-tty-inverted (KILL Sread_terminal: the prompt arm, no tty)",
      ST_PROMPT_IF, ST_PROMPT_IF.replace("(s.flags & SIO_ISATTY) != 0", "(s.flags & SIO_ISATTY) == 0")),
    o("LOCGAP1-term-prompt-or (KILL Sread_terminal: the prompt arm, the flush arm)",
      ST_PROMPT_IF, ST_PROMPT_IF.replace("ld.prompt_next && (s.flags & SIO_RAW) == 0", "ld.prompt_next || (s.flags & SIO_RAW) == 0")),
    o("LOCGAP1-term-prompt-silent (KILL Sread_terminal: the prompt is written)",
      ST_PROMPT, "            PL_write_prompt(gd, ld, false)\n"),
    o("LOCGAP1-term-prompt-none (KILL Sread_terminal: the prompt is written)",
      ST_PROMPT, "            nothing\n"),
    o("LOCGAP1-term-flush-tty-inverted (KILL Sread_terminal: the flush arm, neither stream a tty)",
      ST_FLUSH_IF, ST_FLUSH_IF.replace("(uo.flags & SIO_ISATTY) != 0", "(uo.flags & SIO_ISATTY) == 0")),
    o("LOCGAP1-term-flush-tty-ignored (KILL Sread_terminal: the flush arm, neither stream a tty)",
      ST_FLUSH_IF, ST_FLUSH_IF.replace(" && (uo.flags & SIO_ISATTY) != 0", "")),
    o("LOCGAP1-term-flush-no-output (KILL Sread_terminal: the flush arm)",
      ST_FLUSH_IF, ST_FLUSH_IF.replace("uo !== nothing", "uo === nothing")),
    o("LOCGAP1-term-flush-none (KILL Sread_terminal: the flush arm)",
      ST_FLUSH, "            nothing\n"),
    o("LOCGAP1-term-dispatch-inverted (KILL Sread_terminal: every read)",
      ST_DISPATCH, "        if PL_dispatch(s, PL_DISPATCH_WAIT)\n"),
    o("LOCGAP1-term-dispatch-installed (KILL Sread_terminal: every read)",
      ST_DISPATCH, "        if !PL_dispatch(s, PL_DISPATCH_INSTALLED)\n"),
    o("LOCGAP1-term-dispatch-fail-restore-removed (EQUIVALENT: unreachable)",
      ST_RESTORE_FAIL, "", equivalent=UNREACHABLE),
    o("LOCGAP1-term-dispatch-fail-returns-zero (EQUIVALENT: unreachable)",
      ST_RETURN_FAIL, "            return 0\n        end\n        rc = S_read_wrapped", equivalent=UNREACHABLE),
    o("LOCGAP1-term-read-size-short (KILL Sread_terminal: at most `size` bytes)",
      ST_READ, ST_READ.replace("from, size)", "from, size - 1)")),
    o("LOCGAP1-term-read-from-start (KILL Sread_terminal: the read starts at `from`)",
      ST_READ, ST_READ.replace("mem, from, size", "mem, 1, size")),
    o("LOCGAP1-term-eof-inverted (KILL Sread_terminal: end of file, the newline arm)",
      ST_EOF_IF, ST_EOF_IF.replace("rc == 0 ", "rc != 0 ")),
    o("LOCGAP1-term-eof-other-input (KILL Sread_terminal: another standard input at end of file)",
      ST_SAME, "            if true\n"),
    o("LOCGAP1-term-eof-never-user-input (KILL Sread_terminal: end of file of user_input)",
      ST_SAME, "            if false\n"),
    o("LOCGAP1-term-eof-error-kept (KILL Sread_terminal: Sclearerr(Suser_input))",
      ST_CLEAR, "                ld.prompt_next = true\n"),
    o("LOCGAP1-term-eof-no-rearm (KILL Sread_terminal: prompt.next set at end of file)",
      ST_CLEAR, "                Sclearerr(ui)\n"),
    o("LOCGAP1-term-eof-rearm-false (KILL Sread_terminal: prompt.next set at end of file)",
      ST_CLEAR, "                Sclearerr(ui)\n                ld.prompt_next = false\n"),
    o("LOCGAP1-term-newline-no-rearm (KILL Sread_terminal: a final newline arms the prompt)",
      ST_NL, ST_NL.replace("            ld.prompt_next = true\n", "            nothing\n")),
    o("LOCGAP1-term-newline-rearm-false (KILL Sread_terminal: a final newline arms the prompt)",
      ST_NL, ST_NL.replace("ld.prompt_next = true", "ld.prompt_next = false")),
    o("LOCGAP1-term-newline-next-byte (KILL Sread_terminal: the LAST byte read decides)",
      ST_NL, ST_NL.replace("mem[from + rc - 1]", "mem[from + rc]")),
    o("LOCGAP1-term-newline-first-byte (KILL Sread_terminal: the LAST byte read decides)",
      ST_NL, ST_NL.replace("mem[from + rc - 1]", "mem[from]")),
    o("LOCGAP1-term-newline-any-byte (KILL Sread_terminal: a final newline, not a byte)",
      ST_NL, ST_NL.replace("== UInt8('\\n')", "!= UInt8('\\n')")),
    o("LOCGAP1-term-newline-cr (KILL Sread_terminal: the newline byte)",
      ST_NL, ST_NL.replace("UInt8('\\n')", "UInt8('\\r')")),
    o("LOCGAP1-term-source-not-restored (KILL Sread_terminal: read_source is restored as a copy)",
      ST_RESTORE, "    else\n"),
    o("LOCGAP1-term-source-restored-in-plain-read (KILL Sread_terminal: the plain read leaves read_source alone)",
      ST_READ_ELSE, "        rc = S_read_wrapped(s, mem, from, size)\n        ld.read_source = oldsrc\n    end\n\n    return rc\n"),
    o("LOCGAP1-term-plain-read-from-start (KILL Sread_terminal: the plain read starts at `from`)",
      ST_READ_ELSE, "        rc = S_read_wrapped(s, mem, 1, size)\n    end\n\n    return rc\n"),
    o("LOCGAP1-term-plain-read-eof-logic (KILL Sread_terminal: the plain read is no terminal read)",
      ST_READ_ELSE, "        rc = S_read_wrapped(s, mem, from, size)\n        rc == 0 && (ld.prompt_next = true)\n    end\n\n    return rc\n"),
    o("LOCGAP1-term-copy-aliases-position (KILL Sread_terminal: read_source is a deep copy)",
      "        IOPOS(\n            oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state\n        )\n", "        oldpos\n"),
    o("LOCGAP1-term-copy-swaps-line-and-column (KILL Sread_terminal: every position field)",
      "IOPOS(\n            oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state\n        )", "IOPOS(\n            oldpos.byteno, oldpos.charno, oldpos.linepos, oldpos.lineno, oldpos.esc_state\n        )"),
    o("LOCGAP1-term-copy-drops-byte (KILL Sread_terminal: every position field)",
      "IOPOS(\n            oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state\n        )", "IOPOS(\n            0, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state\n        )"),
    o("LOCGAP1-term-copy-drops-escape (KILL Sread_terminal: every position field)",
      "IOPOS(\n            oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state\n        )", "IOPOS(\n            oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, 0\n        )"),
    o("LOCGAP1-term-copy-drops-file (KILL Sread_terminal: the file atom)",
      "        rs.file,\n        IOPOS(\n            oldpos", "        nothing,\n        IOPOS(\n            oldpos"),
]
