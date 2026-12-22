# ORIGINAL: INIT3's mutant list — setTraditional! and openResourceDB of pl-init.c (src/pl-init.jl); no swipl-devel counterpart.
# tools/mutants/INIT3.py — the mutation battery of INIT3, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT18.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init3_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT3/handoff.md).
# Every `old` was checked (python3 -I text count, mutchk.py) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps (two carry the text up to a trailing comment's start only).
# TARGETS (audit D-0238): grep of src/, test/, tools/ for the names of the step: setTraditional! is called by `_parse_long_option!`, which test/core_lang/test_lb7_swipl.jl
# exercises (`p(["--traditional"])` expects the refusal), so the mutants of setTraditional! and of the `--traditional` branch list it with test_init3_swipl.jl;
# openResourceDB and SWIPL_BOOT_BASE have no caller but test_init3_swipl.jl (src/pl-init.jl's PL_initialise_tail! does not call them; its DIVERGES (5) says so).
# None of these can stall: no loop is made unbounded, no wait is added.
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `Libc.errno(0)` at the start of openResourceDB (O1 below) is listed but is a PROBABILISTIC kill: the test sets errno to 5 as the first statement of the call and
#     the runtime may reset it in between; a survivor there is the test's weakness, not the code's.
#   * `exe === nothing ? nothing : DirName(exe)` as `DirName(tmp)` is observable only for a name of PATH_MAX bytes or more (the 4087-byte directory row kills it).
#   * the `rc === nothing || return rc` of the third name: the home's answer is returned directly, as upstream's `return zip_open_archive(tmp, RC_RDONLY)`.
INIT3T = "test/core_lang/test_init3_swipl.jl"
LB7T = "test/core_lang/test_lb7_swipl.jl"
TARGETS = [INIT3T, LB7T]
T1 = [INIT3T]
T2 = [INIT3T, LB7T]
INIT = "src/pl-init.jl"


def m(id, old, new, targets=T1, file=INIT):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- setTraditional! and the --traditional option ----
    m("INIT3-S1 setTraditional! writes false (KILL 'setTraditional!': traditional === true; 'through parseCommandLineOptions')",
      "    gd.options.traditional = true\n    return true", "    gd.options.traditional = false\n    return true", T2),
    m("INIT3-S2 setTraditional! refuses where the table is absent (KILL 'setTraditional!': the first answer true)",
      "    if gd.atoms.initialised ", "    if !gd.atoms.initialised ", T2),
    m("INIT3-S3 setTraditional! never refuses (KILL 'setTraditional!': NotPortedError)",
      "    if gd.atoms.initialised ", "    if false ", T2),
    m("INIT3-S4 setTraditional! answers false (KILL 'setTraditional!': === true)",
      "    return true\nend\n\n# PORT: pl-init.c memarea_limit", "    return false\nend\n\n# PORT: pl-init.c memarea_limit", T2),
    m("INIT3-S5 setTraditional!'s refusal names another step (KILL 'setTraditional!': step)",
      'SWI-7 only",\n                "R2 LB7"\n            )\n        )\n    end\n    gd.options.traditional = true',
      'SWI-7 only",\n                "R2 LB8"\n            )\n        )\n    end\n    gd.options.traditional = true', T2),
    m("INIT3-P1 the option does not call setTraditional! (KILL 'through parseCommandLineOptions': traditional === true)",
      "        setTraditional!(gd) ", "        nothing ", T2),
    m("INIT3-P2 the option is refused only where the table exists (KILL 'through parseCommandLineOptions': the table-absent row)",
      'if is_longopt(s, "traditional") !== nothing\n        setTraditional!(gd)',
      'if is_longopt(s, "traditional") !== nothing && gd.atoms.initialised\n        setTraditional!(gd)', T2),
    # ---- SWIPL_BOOT_BASE ----
    m("INIT3-K1 the boot state has another name (KILL 'SWIPL_BOOT_BASE'; 'openResourceDB: the search order')",
      'const SWIPL_BOOT_BASE = "boot.prc"', 'const SWIPL_BOOT_BASE = "boot.zip"'),
    # ---- openResourceDB: -x ----
    m("INIT3-O1 errno is not cleared at the start (KILL 'openResourceDB: -x that does not open': the stale errno; probabilistic)",
      "    Libc.errno(0) ", "    nothing "),
    m("INIT3-O2 the -x file is tried for a #! script too (KILL 'openResourceDB: -x': is_hash_bang)",
      "if !is_hash_bang && bootFrom !== nothing", "if bootFrom !== nothing"),
    m("INIT3-O3 the -x file is tried only for a #! script (KILL 'openResourceDB: -x')",
      "if !is_hash_bang && bootFrom !== nothing", "if is_hash_bang && bootFrom !== nothing"),
    m("INIT3-O4 the -x failure test is inverted (KILL 'openResourceDB: -x'; '-x that does not open')",
      "        rc = opener(ld, bootFrom, RC_RDONLY)\n        if rc === nothing", "        rc = opener(ld, bootFrom, RC_RDONLY)\n        if rc !== nothing"),
    m("INIT3-O5 the -x branch answers NULL for an opened file (KILL 'openResourceDB: -x': === :zx)",
      "            fatalError(gd, ld, msg)\n        end\n        return rc", "            fatalError(gd, ld, msg)\n        end\n        return nothing"),
    m("INIT3-O6 the -x fatal error has another text (KILL '-x that does not open': endswith)",
      'Could not open resource database \\"', 'Could not open resource db \\"'),
    m("INIT3-O7 the OS error and 'not a ZIP file' are swapped (KILL '-x that does not open')",
      'err != 0 ? OsError(err) : "not a ZIP file"', 'err == 0 ? OsError(err) : "not a ZIP file"'),
    m("INIT3-O8 'not a ZIP file' in other letters (KILL '-x that does not open': errno 0)",
      '"not a ZIP file"', '"not a zip file"'),
    m("INIT3-O9 no fatal error for a -x file that does not open (KILL '-x that does not open': the text and status)",
      "            fatalError(gd, ld, msg)\n", "            nothing\n"),
    m("INIT3-O10 the -x branch falls through to the other names (KILL 'openResourceDB: -x': the log)",
      "        return rc\n    end\n\n    tmp = replace_extension", "        nothing\n    end\n\n    tmp = replace_extension"),
    m("INIT3-O11 the -x file is opened read-write (KILL 'openResourceDB: -x': the flags)",
      "opener(ld, bootFrom, RC_RDONLY)", "opener(ld, bootFrom, RC_RDWR)"),
    # ---- openResourceDB: the names ----
    m("INIT3-N1 the executable's name gets the extension pr (KILL 'openResourceDB: the search order')",
      'replace_extension(executable, "prc")', 'replace_extension(executable, "pr")'),
    m("INIT3-N2 the executable's own name ends the search only for NULL (KILL 'the search order')",
      "    rc = opener(ld, tmp, RC_RDONLY)\n    rc === nothing || return rc", "    rc = opener(ld, tmp, RC_RDONLY)\n    rc === nothing && return rc"),
    m("INIT3-N3 the directory is taken from the unchecked name (KILL 'name lengths': the 4087-byte directory)",
      "exedir = exe === nothing ? nothing : DirName(exe)", "exedir = DirName(tmp)"),
    m("INIT3-N4 the name beside the executable is swipl.prx (KILL 'the search order')",
      'exedir * "/swipl.prc", RC_RDONLY', 'exedir * "/swipl.prx", RC_RDONLY'),
    m("INIT3-N5 the length test of that name allows PATH_MAX (KILL 'name lengths': 4085)",
      'ncodeunits(exedir) + ncodeunits("/swipl.prc") + 1 < PATH_MAX', 'ncodeunits(exedir) + ncodeunits("/swipl.prc") + 1 <= PATH_MAX'),
    m("INIT3-N6 the length test of that name leaves out the terminator (KILL 'name lengths': 4085)",
      'ncodeunits(exedir) + ncodeunits("/swipl.prc") + 1 < PATH_MAX', 'ncodeunits(exedir) + ncodeunits("/swipl.prc") < PATH_MAX'),
    m("INIT3-N7 swipl.prc ends the search for NULL (KILL 'the search order': the home is tried)",
      '        rc = opener(ld, exedir * "/swipl.prc", RC_RDONLY)\n        rc === nothing || return rc',
      '        rc = opener(ld, exedir * "/swipl.prc", RC_RDONLY)\n        rc === nothing && return rc'),
    m("INIT3-N8 the directory is used without the NULL test (KILL 'name lengths': the 4087-byte directory raises)",
      "if exedir !== nothing && ncodeunits(exedir)", "if true && ncodeunits(exedir)"),
    m("INIT3-N9 the home is used without the NULL test (KILL 'the search order': no home raises)",
      "    if home !== nothing\n        if ncodeunits(home)", "    if true\n        if ncodeunits(home)"),
    m("INIT3-N10 the home name's length test allows PATH_MAX (KILL 'name lengths': 4087)",
      "ncodeunits(home) + 1 + ncodeunits(SWIPL_BOOT_BASE) < PATH_MAX", "ncodeunits(home) + 1 + ncodeunits(SWIPL_BOOT_BASE) <= PATH_MAX"),
    m("INIT3-N11 the home name's length test leaves out the slash (KILL 'name lengths': 4087)",
      "ncodeunits(home) + 1 + ncodeunits(SWIPL_BOOT_BASE) < PATH_MAX", "ncodeunits(home) + ncodeunits(SWIPL_BOOT_BASE) < PATH_MAX"),
    m("INIT3-N12 the home name has no slash (KILL 'the search order'; 'name lengths')",
      'string(home, "/", SWIPL_BOOT_BASE)', "string(home, SWIPL_BOOT_BASE)"),
    m("INIT3-N13 the home's boot state is opened read-write (KILL 'the search order': the flags)",
      'return opener(ld, string(home, "/", SWIPL_BOOT_BASE), RC_RDONLY)', 'return opener(ld, string(home, "/", SWIPL_BOOT_BASE), RC_RDWR)'),
    m("INIT3-N14 a long home leaves another errno (KILL 'name lengths': 36)",
      "Libc.errno(Int(ENAMETOOLONG))", "Libc.errno(Int(ENAMETOOLONG) + 1)"),
    m("INIT3-N15 the 4-argument method opens with a stand-in that never opens (KILL 'the real opener': the swipl.prc row)",
      "return openResourceDB(gd, ld, executable, is_hash_bang, zip_open_archive)", "return openResourceDB(gd, ld, executable, is_hash_bang, (_l, _f, _fl) -> nothing)"),
]
