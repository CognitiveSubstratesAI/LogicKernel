# ORIGINAL: INIT7's mutant list — the licenses of pl-fli.c in src/pl-fli.jl; no swipl-devel counterpart.
# tools/mutants/INIT7.py — the mutation battery of INIT7, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT5.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init7_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT7/handoff.md).
# The rows of the reset hooks and the initialise hooks (A1-D8) are retired: that port of the functions is removed, FLIGAP1's is the one wired
# (tools/mutants/FLIGAP1.py).
# TARGETS (audit D-0238): the test file of the two functions; `PL_license` is also reached through `initGMP!` (tools/mutants/GMPLIC1.py).
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `PL_discard_foreign_frame(ld, fid)` of PL_license: the frame holds two term references and nothing else the test reads; dropping it leaves the
#     local stack longer, which no assertion measures.
#   * `return nothing` after each function: the answer type is `Nothing` and the test reads `=== nothing` only.
INIT7T = "test/core_lang/test_init7_swipl.jl"
TARGETS = [INIT7T]
T = [INIT7T]
S = "src/pl-fli.jl"


def m(id, old, new, targets=T, file=S):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- PL_license, registerForeignLicenses ----
    m("INIT7-E1 PL_license keeps the pair after the initialisation (KILL 'PL_license after initialisation ...': lic_seen facts)",
      "    if gd.initialised\n", "    if !gd.initialised\n"),
    m("INIT7-E2 PL_license puts the pair at the tail (KILL 'PL_license before ...': [mit, gpl])",
      "pushfirst!(gd.foreign_pre_registered_licenses, ForeignLicense(license, module_id))",
      "push!(gd.foreign_pre_registered_licenses, ForeignLicense(license, module_id))"),
    m("INIT7-E3 PL_license swaps the two strings it keeps (KILL 'PL_license before ...': ForeignLicense(gpl, mod_a))",
      "ForeignLicense(license, module_id))", "ForeignLicense(module_id, license))"),
    m("INIT7-E4 PL_license hands the module as the license (KILL 'PL_license after initialisation ...': lic_seen(gpl,mod_a))",
      "PL_put_atom(ld, av, mk_sym(T, Symbol(license)))", "PL_put_atom(ld, av, mk_sym(T, Symbol(module_id)))"),
    m("INIT7-E5 PL_license hands the license as the module (KILL 'PL_license after initialisation ...': lic_seen(gpl,mod_a))",
      "PL_put_atom(ld, av + 1, mk_sym(T, Symbol(module_id)))", "PL_put_atom(ld, av + 1, mk_sym(T, Symbol(license)))"),
    m("INIT7-E6 PL_license looks license/2 up in user (KILL 'PL_license after initialisation ...': no lic_seen fact)",
      'pred = lookupProcedure(mk_sym(T, Symbol("license")), 2, MODULE_system(gd))',
      'pred = lookupProcedure(mk_sym(T, Symbol("license")), 2, MODULE_user(gd))'),
    m("INIT7-E7 PL_license calls nothing (KILL 'PL_license after initialisation ...': no lic_seen fact)",
      "            PL_call_predicate(gd, ld, nothing, PL_Q_NORMAL, pred, av)\n", "            nothing\n"),
    m("INIT7-F1 registerForeignLicenses registers the oldest first (KILL 'registerForeignLicenses': lic_seen order)",
      "    for l in pending\n", "    for l in reverse(pending)\n"),
    m("INIT7-F2 registerForeignLicenses keeps the list (KILL 'registerForeignLicenses': isempty; the second call doubles the facts)",
      "    empty!(gd.foreign_pre_registered_licenses)\n    return nothing\n", "    return nothing\n"),
    m("INIT7-F3 registerForeignLicenses registers nothing (KILL 'registerForeignLicenses': lic_seen facts)",
      "        PL_license(gd, ld, l.license_id, l.module_id)\n", "        nothing\n"),
    m("INIT7-F4 registerForeignLicenses swaps the pair (KILL 'registerForeignLicenses': lic_seen(bsd,mod_c))",
      "PL_license(gd, ld, l.license_id, l.module_id)", "PL_license(gd, ld, l.module_id, l.license_id)"),
]
