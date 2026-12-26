# ORIGINAL: S13DIVSTR4's mutant list: no swipl-devel counterpart.
# Mutation battery of the output redirect, open/4's locale option and wait_for_input/3 (src/os/pl-file.jl, src/os/pl-stream.jl,
# src/os/pl-option.jl). Format: tools/mutate_drive.py's.
# NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
R = "test/files/test_s13divstr_redirect_swipl.jl"
TALL = [
    R,
    "test/files/test_s13divstr_signal_swipl.jl",
    "test/files/test_s13divstr_fileno_swipl.jl",
    "test/core_lang/test_with_output_to_swipl.jl",
    "test/core_text/test_s13strlk_lock.jl",
]
TARGETS = TALL + ["test/core_lang/test_s13rows12_wb.jl"]     # the last one for DIVSTR4-L1 alone
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
O = "src/os/pl-option.jl"
MUTANTS = [
    dict(id="DIVSTR4-R1 the redirect's stream is UTF-8 (KILL enc, format_enc)", file=F, targets=TALL,
         old="        stream.encoding = ENC_WCHAR\n        ctx.stream = stream\n",
         new="        stream.encoding = ENC_UTF8\n        ctx.stream = stream\n"),
    dict(id="DIVSTR4-R2 the text's length counts bytes (KILL enc, codes)", file=F, targets=TALL,
         old="            len = ctx.size[] ÷ 4 ", new="            len = ctx.size[] "),
    dict(id="DIVSTR4-R3 the length is searched for, up to the first zero (KILL nul)", file=F, targets=TALL,
         old="PL_unify_wchars_diff(ld, out, tail, ctx.out_format, len, wide)",
         new="PL_unify_wchars_diff(ld, out, tail, ctx.out_format, -1, wide)"),
    dict(id="DIVSTR4-R4 the tail is not passed on (KILL codes_tail, chars_tail)", file=F, targets=TALL,
         old="PL_unify_wchars_diff(ld, out, tail, ctx.out_format, len, wide)",
         new="PL_unify_wchars_diff(ld, out, 0, ctx.out_format, len, wide)"),
    dict(id="DIVSTR4-R5 no message for a closed waiting output (KILL popOutputContext says)", file=F, targets=TALL,
         old="            err === nothing || Sdprintf(\n", new="            err !== nothing || Sdprintf(\n"),
    dict(id="DIVSTR4-R6 a closed waiting output becomes current again (KILL popped)", file=F, targets=TALL,
         old='            )\n            s = process_stream(ld, SNO_USER_OUTPUT)         # Soutput\n', new='            )\n'),
    dict(id="DIVSTR4-L1 the locale is not checked with the options (KILL locale_first)", file=O, targets=["test/core_lang/test_s13rows12_wb.jl"],
         old="        l === nothing && return (false, nothing)\n        releaseLocale(l)\n",
         new="        l === nothing || releaseLocale(l)\n"),
    dict(id="DIVSTR4-L2 a null stream has no locale (KILL null_locale)", file=F, targets=TALL,
         old="    initStreamLocale(ld, s)                          # pl-stream.c Snew\n    s.unicode_atoms",
         new="    s.unicode_atoms"),
    dict(id="DIVSTR4-W1 wait_for_input does not see what Julia holds (KILL wait_held)", file=F, targets=TALL,
         old="            io = S__julia_io(s)\n", new="            io = nothing\n"),
    dict(id="DIVSTR4-W2 a signal does not end the wait (KILL wait_throw)", file=F, targets=TALL,
         old="    rc = S__poll(ld, ios, poll_map, to)\n    errnum", new="    rc = S__poll(nothing, ios, poll_map, to)\n    errnum"),
    dict(id="DIVSTR4-W3 a handled signal is the end of the time (KILL wait_again)", file=F, targets=TALL,
         old="        PL_handle_signals(ld) < 0 && return reinterpret(foreign_t, -1)      # goto out: exception\n        rc = S__poll(ld, ios, poll_map, to)\n",
         new="        PL_handle_signals(ld) < 0 && return reinterpret(foreign_t, -1)      # goto out: exception\n        rc = 0\n"),
    dict(id="DIVSTR4-W4 what Julia holds is not marked in the entry (KILL bytes a Julia IO holds)", file=S, targets=TALL,
         old="                fds[i] = F(f.fd, f.events, _POLLIN)\n", new=""),
    dict(id="DIVSTR4-W5 every IO counts as holding input (KILL bytes a Julia IO holds)", file=S, targets=TALL,
         old="    h !== nothing && events == _POLLIN && S__uv_ready(h.io)\n", new="    h !== nothing && events == _POLLIN\n"),
]
