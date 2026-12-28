# ORIGINAL: S13FATAL3's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/S13FATAL3.py - what leaves a function upstream never returns from (`ProcessEnded`, src/pl-init.jl; pl-init.c:2110-2340), the 12 checks of a
# handle (pl-fli.c:188-238) and the flag of retractall/1 (pl-proc.c:3284). Format: tools/mutate_drive.py's. Nothing was run: the verdicts are the battery's.
N = "test/core_lang/test_s13fatal3.jl"
N1 = "test/core_lang/test_s13fatal1.jl"
N2 = "test/core_lang/test_s13fatal2.jl"
NX = "test/core_lang/test_fli_next10_swipl.jl"
WB = "test/core_lang/test_s13divfli_wb.jl"
PR = "test/core_lang/test_s13divprof1_swipl.jl"
TARGETS = [N, N1, N2, NX, WB, PR]

INIT, FLI = "src/pl-init.jl", "src/pl-fli.jl"
OFF = "    if !(p >= 0 && p < ld.lTop)                             # !onStack(local, p)\n        "
AT = "    p = t                                                   # Word p = valTermRef(t)\n"
NORET, RET = "PL_api_error_noreturn(ld, ", "PL_api_error(ld, "


def m(i, file, old, new, targets):
    return dict(id="S13FATAL3-" + i, file=file, targets=targets, old=old, new=new)


def goes_on(i, before, text, after=""):
    """the report is made and the check returns: the functions that call it would go on with the bad handle"""
    old = before + NORET + '"' + text + '")\n' + after
    return m(i, FLI, old, old.replace(NORET, RET), [N, NX, WB])


def head(name):
    return "function " + name + "(ld::PL_local_data{T}, t::Int)::Nothing where {T}\n" + AT + OFF


MUTANTS = [
    # the one exception and the port's report before it
    m("plain-error", INIT, "::Union{} = throw(ProcessEnded(128 + 6, report))", "::Union{} = error(report)", [N, N1, NX]),
    m("status", INIT, "throw(ProcessEnded(128 + 6, report))", "throw(ProcessEnded(1, report))", [N, NX]),
    m("silent-fatal", INIT, "        fatalError(ld, msg)\n    finally\n        process_ended(", "    finally\n        process_ended(", [N, N1, N2]),
    m("silent-system", INIT, "        sysError(ld, msg)\n    finally\n        process_ended(", "    finally\n        process_ended(", [N, N2]),
    m("silent-api", INIT, "        PL_api_error(ld, msg)\n    finally\n        process_ended(", "    finally\n        process_ended(", [N, NX, WB]),
    m("no-engine-api", INIT, '    end\n    process_ended(string("ERROR: API error: ", msg))\n', "    end\n    return nothing\n", [N]),
    m("showerror", INIT, '"ProcessEnded: the process ended with status ", e.status, ": ", e.msg)', '"ProcessEnded: ", e.msg)', [N]),
    # the 12 checks
    goes_on("term-range", head("check_term_t"), "invalid term_t $t (out of range)"),
    goes_on("term-freed", "", "invalid term_t $t (freed)", "    end\n\n    (in_foreign_argv"),
    goes_on("term-frame", "in_query_arguments(ld, p)) &&\n        return nothing\n\n    ", "invalid term_t $t (not in any foreign frame)"),
    goes_on("user-range", head("check_user_term_t"), "invalid term_t $t (out of range)"),
    goes_on("user-freed", "", "invalid term_t $t (freed)", "    end\n\n    in_foreign_frame(ld, p) != 0"),
    goes_on("user-frame", "    in_foreign_frame(ld, p) != 0 && return nothing\n\n    ", "invalid term_t $t (not in any foreign frame)"),
    goes_on("functor-tag", "", "invalid functor_t $(f) (bad tag)"),
    goes_on("functor-range", "", "invalid functor_t $(f) (out of range)"),
    goes_on("functor-hole", "", "invalid functor_t $(f) (no valid functor at this index)"),
    goes_on("atom-tag", "", "invalid atom_t $(a) (bad tag)"),
    goes_on("atom-range", "", "invalid atom_t $(a) (out of range)"),
    goes_on("atom-hole", "", "invalid atom_t $(a) (no valid atom at this index)"),
    # the sites that answered a value
    m("predicate-arity", FLI, "    if arity < 0 || arity > MAXARITY\n        " + NORET + '"invalid arity $arity (out of range)")\n    end\n    isvalid(String, name)',
      "    arity = clamp(arity, 0, MAXARITY)\n    isvalid(String, name)", [N]),
    m("new-functor", FLI, '    fatalError_noreturn(ld, "Arity out of range: $arity")                # ',
      '    fatalError(ld, "Arity out of range: $arity"); return word(0)                # ', [N]),
    m("close-frame", "src/pl-wam.jl", 'sysError_noreturn(ld, "PL_close_foreign_frame()', 'sysError(ld, "PL_close_foreign_frame()', [N, N2]),
    # who sees it on its way to the host
    m("hook", "src/pl-atom.jl", "        e isa ProcessEnded && rethrow()", "        false && rethrow()", [N]),
    m("unwind", "src/pl-wam.jl", "                e isa ProcessEnded || _abandon_query(ld, qid)\n", "                _abandon_query(ld, qid)\n", [N]),
    # retractall/1 (audit D-1672 item 3)
    m("retractall-det", "src/pl-proc.jl", '"retractall", 1, pl_retractall1_va,\n        PL_FA_NONDETERMINISTIC | ', '"retractall", 1, pl_retractall1_va,\n        ', [N, PR]),
]
