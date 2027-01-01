# ORIGINAL: S13AGC's mutant list — the settings a new atom table starts with, the check mode's report in `register_atom`, and the atom
# references of ssl4pl.c, crypto4pl.c and yaml4pl.c at the revisions of the target af9e2e7e; no swipl-devel counterpart.
# TARGETS (audit D-0238): the test files that run the mutated code.
C = "test/core_lang/test_s13agc_wb.jl"
P = "test/library/test_s13agcpkg_wb.jl"
TARGETS = [C, P, "test/core_lang/test_s13agm3_wb.jl", "test/core_lang/test_s13g1a_wb.jl", "test/core_lang/test_s13g1b_swipl.jl",
           "test/library/test_s13atref2_wb.jl", "test/library/test_s13relp_wb.jl", "test/library/test_s13sslt_wb.jl",
           "test/library/test_s13ssl1_swipl.jl", "test/library/test_s13yaml_swipl.jl"]
ATOM = [C, "test/core_lang/test_s13agm3_wb.jl", "test/core_lang/test_s13g1a_wb.jl", "test/core_lang/test_s13g1b_swipl.jl"]
SSL = [P, "test/library/test_s13atref2_wb.jl", "test/library/test_s13sslt_wb.jl", "test/library/test_s13ssl1_swipl.jl"]
YAML = [P, "test/library/test_s13relp_wb.jl", "test/library/test_s13yaml_swipl.jl"]
A = "src/pl-atom.jl"
S = "packages/ssl/ssl4pl.jl"
H = "packages/ssl/crypto4pl.jl"
Y = "packages/yaml/yaml4pl.jl"


def m(id, old, new, file, targets, **more):
    return dict(id=id, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    m("S13AGC-1 a new atom table has the margin 0 (swipl: 10000): no atom collection starts by itself", "const _AGC_MARGIN = 10000\n",
      "const _AGC_MARGIN = 0\n", A, ATOM),
    m("S13AGC-17 a new atom table does not take the margin at its start (do_init_atoms)",
      "atoms.margin, atoms.check_freed = _atom_gc_settings()", "atoms.check_freed = _atom_gc_settings()[2]", A, ATOM),
    m("S13AGC-2 the check mode is on by default", "(_AGC_MARGIN, false)\n", "(_AGC_MARGIN, true)\n", A, ATOM),
    m("S13AGC-3 register_atom does not report a freed atom",
      "    atoms.check_freed && check_freed_atom(p)                    # ORIGINAL: the check mode of the atom GC\n", "", A, ATOM),
    m("S13AGC-4 ssl_switch_config does not hold the new configuration",
      "    PL_register_atom(atoms, new_config.atom)\n", "", S, SSL),
    m("S13AGC-5 ssl_switch_config: the same configuration is switched to again", "    new_config === old && return nothing\n", "", S, SSL),
    m("S13AGC-6 ssl_switch_config: switched twice, the configuration between stays held",
      "        PL_unregister_atom(atoms, old.atom)                 # switched twice\n", "", S, SSL),
    m("S13AGC-7 ssl_switch_config gives the first configuration back too", "s, new_config.gd.ssl_orig_idx)\n", "s, SSL_IDX)\n", S, SSL),
    m("S13AGC-8 ssl_close keeps the configuration switched to",
      "            if used !== nothing && used !== instance.config\n", "            if false\n", S, SSL),
    m("S13AGC-9 hash_close keeps the context's atom",
      "    atoms === nothing || PL_unregister_atom(atoms, ctx.atom)    # see pl_crypto_open_hash_stream\n", "", H, SSL),
    m("S13AGC-10 a hash stream that cannot be unified takes no reference before it is closed",
      "    PL_register_atom(ld.atoms, context.atom)                # unregisters the context atom\n", "", H, SSL),
    m("S13AGC-11 a hash stream that cannot be unified raises nothing", "    return PL_uninstantiation_error(ld, new) ? FTRUE : FFALSE\n", "    return FFALSE\n", H, SSL,
      equivalent="PL_unify_stream has raised uninstantiation_error(new) before: unify_stream_ref (src/os/pl-file.jl:1829) raises for every bound term it "
      "cannot unify, and PL_error (src/pl-error.jl _PL_error_open) does not overrule a pending exception; swipl's ball has unify_stream_ref's context too"),
    m("S13AGC-12 the emitter does not hold its stream's atom", "        PL_register_atom(gd.atoms, ref.stream)\n", "", Y, YAML),
    m("S13AGC-13 release_emitter keeps the stream's atom",
      "    ref.stream != 0 && PL_unregister_atom(gd.atoms, ref.stream, ld)\n", "", Y, YAML),
    m("S13AGC-14 the emitter keeps its stream locked",
      "    PL_release_stream(ld, fd) || return FFALSE                   # only verify; locked when emitting\n", "", Y, YAML),
    m("S13AGC-15 a recursive yaml_emit_event is not refused", "    if ref.fd !== nothing\n", "    if false\n", Y, YAML),
    m("S13AGC-16 the emitter stays marked as emitting", "        ref.fd = nothing\n", "        nothing\n", Y, YAML),
]
