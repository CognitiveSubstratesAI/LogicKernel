# ORIGINAL: the mutant list of S13TGTF, the changes of the smaller C files from V10.1.21 to af9e2e7e (11.1.0); the list itself is the
# kernel's own. tools/mutants/S13TGTF.py: each id names the testset that kills it. NOTHING was run when this list was written.
FLI = "test/core_lang/test_sync1110_fli.jl"
DIV = "test/core_lang/test_s13divfli_wb.jl"
POS = "test/core_text/test_read_positions_swipl.jl"
GC = "test/core_lang/test_g1gc_safe_points.jl"
RT = [POS]
SRC = "test/db/test_sync1110_srcfile.jl"
ST = [SRC, "test/db/test_source_file_swipl.jl"]
SMALL = "test/core_lang/test_sync1110_small.jl"
TX = "test/core_lang/test_transaction_swipl.jl"
DWIM = "test/core_lang/test_dwim_swipl.jl"
LCGC = "test/core_lang/test_sync10121_localcgc.jl"
TARGETS = [FLI, DIV, POS, GC, *ST, SMALL, TX, DWIM, LCGC, "test/core_lang/test_prof1_swipl.jl"]
F = 'src/pl-fli.jl'
E = 'src/pl-error.jl'
R = 'src/pl-read.jl'
S = 'src/pl-srcfile.jl'


def m(id, old, new, file=F, targets=[FLI, DIV]):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


def _gate(ref, call):
    "The check of `ref` just before `call`, as a stub writes it."
    return ("    valid_term_t(ld, %s)" % ref).ljust(56) + "# valid_term_t(%s)\n    return %s" % (ref, call)


MUTANTS = [
    m('TGF-F1 a compared reference is not checked (KILL syf1 PL_compare)', _gate('t2', 'PL_compare(ld, t1, t2)'), '    return PL_compare(ld, t1, t2)'),
    m('TGF-F2 an integer test does not check (KILL syf1 PL_is_integer)', _gate('t', 'PL_is_integer(ld, t)'), '    return PL_is_integer(ld, t)'),
    m('TGF-F3 the LD form checks again (KILL syf4)', '    return @inline _isInteger_p(ld, t)', '    valid_term_t(ld, t)\n    return @inline _isInteger_p(ld, t)'),
    m('TGF-F4 the context module is not pinned (KILL syf5)', '        m = pinModulePtr(m)\n    end\n\n    return m\n', '        m = m\n    end\n\n    return m\n'),
    m('TGF-F5 without a frame the module is that of the engine (KILL syf5)',
      'm = fr != 0 ? gd.modules[contextModule(gd, ld, fr)] : MODULE_user(gd)', 'm = fr != 0 ? gd.modules[contextModule(gd, ld, fr)] : MODULE_system(gd)'),
    m('TGF-R1 new_position does not collect (KILL g52)', '1 + arity, ALLOW_GC, :new_position)', '1 + arity)', file=R, targets=[GC, POS]),
    m('TGF-R2 a range ends where it starts (KILL the rows of an atomic token)', 'ld.gstack[argp + 2] = consInt(end_) ', 'ld.gstack[argp + 2] = consInt(start) ', file=R, targets=RT),
    m('TGF-R3 the tail position of a list is its elements (KILL the rows of a partial list)', 'ld.slots[pv + 2 + 1] = makeRefG(argp + 4) ',
      'ld.slots[pv + 2 + 1] = makeRefG(argp + (token.start < 200 ? 3 : 4)) ', file=R, targets=RT),  # near the start only: boot reads lists too
    m('TGF-R4 the functor of a compound ends where it starts (KILL the rows of a compound)',
      'argp = new_position(ld, f.pin, :term_position, 5)\n        argp == 0 && return 0\n        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start)\n        ld.gstack[argp + 3] = consInt(token.start)  # argp[2] = consInt(token->start)\n        ld.gstack[argp + 4] = consInt(token.end_) ',
      'argp = new_position(ld, f.pin, :term_position, 5)\n        argp == 0 && return 0\n        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start)\n        ld.gstack[argp + 3] = consInt(token.start)  # argp[2] = consInt(token->start)\n        ld.gstack[argp + 4] = consInt(token.start) ', file=R, targets=RT),
    m('TGF-R5 the argument position of a bracket is its end (KILL the rows of a brace term)', 'ld.slots[pa + 1] = makeRefG(argp + 3) ',
      'ld.slots[pa + 1] = makeRefG(argp + 2) ', file=R, targets=RT),
    m('TGF-S1 the last reference is dropped without the lock\'s half (KILL syg1: the count)', '        elseif refs == 1\n            return false ',
      '        elseif refs == 0\n            return false ', file=S, targets=ST),
    m('TGF-S2 a count of 0 is not repaired (KILL syg2)', '            @atomic sf.references = UInt32(0x4000000)\n', '            return false\n', file=S, targets=ST),
    m('TGF-S3 a file with one reference is taken whatever its state (KILL syg1, the hole)', '(sf === nothing || sf.magic != SF_MAGIC) && return nothing\n        acquireSourceFile(sf)\n',
      '(sf === nothing || sf.magic != SF_MAGIC) && return nothing\n', file=S, targets=ST),
    m('TGF-S4 a procedure without clauses of the file stays (KILL syg4)', '                (isempty(sf.modules) && !hasClausesFromSourceFile(def, sf))\n',
      '                false\n', file=S, targets=ST),
    m('TGF-S5 an erased clause counts (KILL syg4)', 'cl.owner_no == sf.index && (cl.flags & CL_ERASED) == 0 && return true',
      'cl.owner_no == sf.index && return true', file=S, targets=ST),
    m('TGF-T1 the start generation is not set (KILL sys1)', '        ld.transaction.gen_start = gen\n', '', file='src/pl-transaction.jl', targets=[SMALL, TX]),
    m('TGF-D1 a volatile procedure is answered (KILL sys2)', '(isVolatileProcedure(proc) || !acquireTableProcedure(m, key, proc)) && continue',
      '!acquireTableProcedure(m, key, proc) && continue', file='src/pl-dwim.jl', targets=[SMALL, DWIM]),
    m('TGF-D2 the reference is kept (KILL sys2)', '        releaseProcedureRef(proc)\n        found &&', '        found &&', file='src/pl-dwim.jl', targets=[SMALL, DWIM]),
    m('TGF-P1 the profiler leaves procedure GC on (KILL sys3)', '        disableProcedureGC(gd)                              # until', '        nothing                                             # until', file='src/pl-prof.jl',
      targets=[SMALL, "test/core_lang/test_prof1_swipl.jl"]),
    m('TGF-C1 the local clause GC runs with gc_code false (KILL lc09)', 'localClauseGCDue(ld) && gcCodeLevel(gd.modules.gc_sync) != GC_CODE_FALSE &&',
      'localClauseGCDue(ld) &&', file='src/pl-setup.jl', targets=[LCGC]),
]
# the stubs of pl-error.c: the check of each last reference dropped
for ref, call in (
    ("actual", "PL_uninstantiation_error(ld, actual)"), ("actual", "PL_type_error(ld, expected, actual)"),
    ("actual", "PL_domain_error(ld, expected, actual)"), ("actual", "PL_existence_error(ld, type, actual)"),
    ("obj", "PL_permission_error(ld, op, type, obj)"), ("t", "PL_get_integer_ex(ld, t)"), ("t", "PL_get_bool_ex(ld, t)"),
    ("t", "PL_get_char_ex(ld, t, eof)"), ("t", "PL_unify_list_ex(ld, l, h, t)"), ("l", "PL_unify_nil_ex(ld, l)"),
    ("t", "PL_get_list_ex(ld, l, h, t)"), ("l", "PL_get_nil_ex(ld, l)"), ("t", "PL_unify_bool_ex(ld, t, val)"),
):
    MUTANTS.append(m('TGF-E-%s-unchecked (KILL syf1, syf2)' % call.split('(')[0], _gate(ref, call), '    return ' + call, file=E))
