# ORIGINAL: S13RULE1M's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1m_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1m_wb.jl"
CS = "test/core_lang/test_cstack.jl"
LS = "test/core_text/test_locale_stream_swipl.jl"
TARGETS = [TW, CS, LS]
OS = "src/os/pl-os.jl"
MUTANTS = [
    dict(id="S13RULE1M-O1 the count is Julia's (KILL `LK.CpuCount() == n` with another CPU_THREADS)", file=OS, targets=[TW],
         old="CpuCount()::Int = Int(ccall(:sysconf, Clong, (Cint,), Cint(Sys.isapple() ? 58 : 84)))", new="CpuCount()::Int = Sys.CPU_THREADS"),
    dict(id="S13RULE1M-O2 a shell saves no terminal (KILL `before + 3`)", file=OS, targets=[TW],
         old="    ctty = save_ctty((no(Suser_input(ld)), no(Suser_output(ld)), no(Suser_error(ld))))\n", new="    ctty = save_ctty((-1, -1, -1))\n"),
    dict(id="S13RULE1M-O3 a shell does not give the duplicates back (KILL `== before` after the shell)", file=OS, targets=[TW],
         old="            restore_ctty(ctty) ", new="            #"),
    dict(id="S13RULE1M-O4 a shell that does not start keeps the duplicates (KILL the last `== before`)", file=OS, targets=[TW],
         old="        close_ctty(ctty)\n", new=""),
    dict(id="S13RULE1M-C1 a fatal signal ends the process by exit() (KILL `p.termsignal == 8`)", file="src/os/pl-cstack.jl", targets=[TW],
         old="    os !== nothing && gd.halt_exit && _os_kill_default(sig)\n", new=""),
    dict(id="S13RULE1M-C2 the handler of the signal stays (KILL `p.termsignal == 8`)", file="src/pl-setup.jl", targets=[TW],
         old="        ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), sig, C_NULL) ", new="        #"),
    dict(id="S13RULE1M-C3 the alarm's action stays (KILL `alarm 0`)", file="src/os/pl-cstack.jl", targets=[TW],
         old="        set_sighandler(os, SIGALRM, OSIG_DFL) ", new="        #"),
    dict(id="S13RULE1M-B1 -b is not a boot session (KILL `halts == [0]`)", file="src/pl-init.jl", targets=[TW],
         old="    gd.bootsession && return PL_initialise_boot!(gd, ld, os_signals)", new="    false && return PL_initialise_boot!(gd, ld, os_signals)"),
    dict(id="S13RULE1M-B2 the archive is not closed (KILL the state read back)", file="src/pl-init.jl", targets=[TW],
         old="    if Sclose(s, ld) != 0 || zip_close_archive(rca) != 0\n", new="    if Sclose(s, ld) != 0\n"),
    dict(id="S13RULE1M-B3 a boot file that fails is no failure (KILL `== [1]`)", file="src/pl-init.jl", targets=[TW],
         old="    compileFileList(gd, ld, s, gd.cmdline.appl_argv) || return false\n", new="    compileFileList(gd, ld, s, gd.cmdline.appl_argv) || return true\n"),
    dict(id="S13RULE1M-B4 the message names the new archive (KILL `<none>`)", file="src/pl-init.jl", targets=[TW],
         old='    rcpath = "<none>" ', new='    rcpath = something(o.compileOut, "a.out") #'),
    dict(id="S13RULE1M-B5 the caller's engine is not put back (KILL `GLOBAL_LD() === ld`)", file="src/pl-init.jl", targets=[TW],
         old="    finally\n        TLD_set_LD(me)\n        append!(gd.halt_exited, bd.halt_exited)\n", new="    finally\n        append!(gd.halt_exited, bd.halt_exited)\n"),
    dict(id="S13RULE1M-L1 format/2 reads the strings the stream was made with (KILL `1,234,567`, PORT-D3 `now`)", file="src/os/pl-locale.jl", targets=[TW, LS],
         old="    l.serial == 0 && return l\n    gd = _query_gd(ld)\n", new="    return l\n    gd = _query_gd(ld)\n"),
]
