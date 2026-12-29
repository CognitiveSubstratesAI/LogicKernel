# ORIGINAL: D1's mutant list — no swipl-devel counterpart.
# tools/mutants/D1f.py — the mutation battery of D1 (R2: clause references as blobs, pl-dbref.c; assert/2, asserta/2, assertz/2 and
# the Ref of '$record_clause'/4 in pl-comp.c; erase/1's clause branch in pl-rec.c; D-0227 item 6, design evidence/r2/design/flags_rest.md
# §4 D11), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). The format is tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. One mutant per decision of the step: the blob type
# and its registration (D1-1…D1-4, D1-60, D1-61), the payload, the clause table and the mark (D1-5…D1-15), the readers (D1-16…D1-25),
# assert/2 (D1-26…D1-33, D1-40), '$record_clause'/4 (D1-34…D1-39, D1-42), erase/1 (D1-50…D1-56).
# NOT RUN YET (written edit-only, 2026-10-29): the verdict column below is what the rows are DESIGNED to kill; the first hand-run
# (tools/mutate.sh, one tree each) replaces this header with the true result. EQUIVALENT, each with its reason:
#   * the name atom of the registration (D1-4): `PL_register_blob_type` looks `type.name` up when the name atom is 0
#     (pl-atom.jl:2359-2360), and "clause" is the built-in ATOM_clause either way;
#   * `record_clause`'s assertion that the clause is not erased (D1-37): the clause was added by the call before it;
# (D1-54, erase/1 ignoring `retractClauseDefinition!`'s result, was declared equivalent and was NOT: the result is also false when an event listener
# vetoes the retract (src/pl-proc.jl:756-758); row ev1v07 of test_event_swipl.jl tells it apart, and that file is in the mutant's targets since MUTREFIT D1f, D-0452 item 4a.)
# D1-56 (erase/1's test of the reference type) is killed since D2: `PL_get_dbref` answers a record reference too, rows r65 and r67 of
# test/db/test_record_swipl.jl run the record branch of erase/1 (D-0252).
# D-0230 item 1 adds D1-70…D1-98 (clause/3, '$clause'/4, '$rule'/3: unify_definition's bound branch, decompile_bindings!, clause_ndet's
# by-reference branch and the loop). Declared EQUIVALENT with their code reasons: D1-96 was (the CLAUSE_TYPE_MASK test) and is KILLED since D1F-KILL-1: a unit clause whose head is itself a `:-`/`=>`/`?=>` compound, rows c39-c43. D1-95
# (protected_predicate in the by-reference branch) was declared equivalent while protect_static_code and iso were constant false; since R2 F1b they
# are settable and row sf80 of test/core_lang/test_set_flag_swipl.jl kills it (D-0291 item 2c). D1-90/D1-91 (the garbage third/fourth argument of clause/2) may
# survive in a quiet test: a survivor is then reported, not declared equivalent.
# D-0230 piece (d) adds D1-100...D1-119 (instance/2 and fixup_ssu, pl-rec.c; rows n01-n20). Declared EQUIVALENT with their code reasons:
# D1-117 (GOAL_CLAUSE: no frame under reset/3 runs a goal clause, so none is captured by shift/1; reason on the mutant). D1-118 (visibleClause) was declared
# equivalent and was NOT, since LB6a: a reload erases the old clauses at the reload generation WITHOUT CL_ERASED (pl-srcfile.jl:286), so during a reload only the
# visibility test turns an old clause's reference away; the D1-118 testset of test_clause_ref_swipl.jl kills it (MUTREFIT D1f, D-0452 item 4b). D1-119
# (the reference type) is killed since D2 by rows r73/r75 of test/db/test_record_swipl.jl (D-0252).
# Not run yet: a survivor among D1-105...D1-109 (the reference arithmetic) is reported, not declared equivalent.
# D-0238 item 4: every test file that exercises the mutated code, not only the step's own file. T: the files that make or erase a
# clause reference or read a blob (assert/retract/retractall rows, the blob ranks, the loader's message encoder); T8: + the
# clause/3 family's other readers (clause/2 rows, the module-path rows) for the pl-comp.jl clause/3 mutants (D1-70...).
T = ["test/db/test_clause_ref_swipl.jl", "test/db/test_assert_swipl.jl", "test/db/test_retract_swipl.jl",
     "test/db/test_retractall_swipl.jl", "test/core_lang/test_blob.jl", "test/files/test_load_swipl.jl"]
T8 = T + ["test/db/test_clause_swipl.jl", "test/core_lang/test_module_path.jl"]
TARGETS = T8
# each mutant's own targets are in TARGETS: the baseline runs them unmutated (mutate_ci.py plan refuses the list else)
TARGETS = TARGETS + [
    "test/core_lang/test_event_swipl.jl",
    "test/db/test_record_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
]
TEV = "test/core_lang/test_event_swipl.jl"   # D1-54: a listener's veto makes retractClauseDefinition! answer false (pl-proc.jl:756-758), row ev1v07
TREC = "test/db/test_record_swipl.jl"      # D2: record references reach erase/1 and instance/2 (D1-56, D1-119)
B = "src/pl-dbref.jl"
K = "src/pl-comp.jl"
R = "src/pl-rec.jl"
G = "src/pl-global.jl"
I = "src/pl-incl.jl"
MUTANTS = [
    # ---- the blob type and its registration
    dict(id="D1-1 the clause blob type is not unique", file=B, targets=T,
         old='PL_BLOB_UNIQUE | PL_BLOB_LOCAL,\n    "clause",\n',
         new='UInt32(0),\n    "clause",\n'),
    dict(id="D1-2 the clause blob type has another name", file=B, targets=T,
         old='PL_BLOB_UNIQUE | PL_BLOB_LOCAL,\n    "clause",\n',
         new='PL_BLOB_UNIQUE | PL_BLOB_LOCAL,\n    "clauses",\n'),
    dict(id="D1-3 initDBRef! registers nothing", file=B, targets=T,
         old='''    PL_register_blob_type(atoms, clause_blob, builtin_atom("clause"))''',
         new='''    nothing'''),
    dict(id="D1-4 the registration is given no name atom", file=B, targets=T,
         old='''    PL_register_blob_type(atoms, clause_blob, builtin_atom("clause"))''',
         new='''    PL_register_blob_type(atoms, clause_blob, UInt64(0))''',
         equivalent="PL_register_blob_type looks type.name up when the name atom is 0 (src/pl-atom.jl:2359-2360, lookupAtom :2506 -> the unique-chain "
                    "scan :2462-2469 finds the built-in \"clause\" atom registerBuiltinAtoms stored, :2555-2575), and \"clause\" is the built-in "
                    "ATOM_clause either way; atom_name is read by no code in src/, only by the two asserts of test_clause_ref_swipl.jl's blob-type testset, which compare it with builtin_atom(\"clause\") (so does the mutant)"),
    dict(id="D1-60 the database does not call initDBRef!", file="src/pl-setup.jl", targets=T,
         old='''    initDBRef!(atoms)                          # initDBRef (setup:146): the clause blob type (D1)
''',
         new=''''''),
    dict(id="D1-61 DBREF_CLAUSE is CL_ERASED", file=I, targets=T,
         old='''const DBREF_CLAUSE = UInt32(0x0020)''',
         new='''const DBREF_CLAUSE = UInt32(0x0001)'''),
    # ---- the payload, the clause table and the mark
    dict(id="D1-5 acquire_clause_blob does not mark the clause", file=B, targets=T,
         old='''    ATOMIC_OR(clause, Val(:flags), DBREF_CLAUSE)''',
         new='''    ATOMIC_OR(clause, Val(:flags), UInt32(0))'''),
    dict(id="D1-6 release_clause_blob does not clear the mark", file=B, targets=T,
         old='''Val(:flags), flags, flags & ~DBREF_CLAUSE)''',
         new='''Val(:flags), flags, flags)'''),
    dict(id="D1-7 release_clause_blob answers false", file=B, targets=T,
         old='''        unallocClause!(gd, clause)
    end
    return true''',
         new='''        unallocClause!(gd, clause)
    end
    return false'''),
    dict(id="D1-8 lookup_clref never acquires", file=B, targets=T,
         old='''    acquire_clause_blob,\n''',
         new='''    nothing,\n'''),
    dict(id="D1-9 lookup_clref acquires an atom it only found", file=B, targets=T,
         old='''    w, _ = lookupBlob(gd.atoms, bytes, length(bytes), clause_blob, clause, ld)\n''',
         new='''    w, _ = lookupBlob(gd.atoms, bytes, length(bytes), clause_blob, clause, ld)\n'''
             '''    acquire_clause_blob(clause, w)\n'''),
    dict(id="D1-10 the payload is not the table's number", file=B, targets=T,
         old='''_clref_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial]))''',
         new='''_clref_bytes(serial::Int)::Vector{UInt8} = collect(reinterpret(UInt8, Int64[serial + 1]))'''),
    dict(id="D1-11 a clause's number is not remembered", file=B, targets=T,
         old='''        gd.clause_serials[clause] = serial''',
         new='''        nothing'''),
    dict(id="D1-12 every reference gets a new number", file=B, targets=T,
         old='''    serial = get(gd.clause_serials, clause, 0)''',
         new='''    serial = 0'''),
    dict(id="D1-13 clause_clref does not check the blob type", file=B, targets=T,
         old='''    at.type === clause_blob || return nothing                   # type == &clause_blob''',
         new='''    nothing'''),
    dict(id="D1-14 clause_clref does not check that it is given a blob", file=B, targets=T,
         old='''Union{Nothing, Clause{T}} where {T}
    is_blob(aref) || return nothing''',
         new='''Union{Nothing, Clause{T}} where {T}
    nothing'''),
    dict(id="D1-15 a new clause is not entered in the table", file=B, targets=T,
         old='''        push!(gd.clause_refs, clause)''',
         new='''        nothing'''),
    # ---- the readers
    dict(id="D1-16 PL_unify_clref does not unify", file=B, targets=T,
         old='    a = lookup_clref(gd, clause, ld)\n    rc = PL_unify_atomic(ld, t, a)',
         new='    a = lookup_clref(gd, clause, ld)\n    rc = true'),
    dict(id="D1-17 PL_put_clref does not put", file=B, targets=T,
         old='''    PL_put_atom(ld, t, a)                                       # _PL_put_atomic(t, a)''',
         new='''    nothing'''),
    dict(id="D1-18 PL_is_dbref is true for every atom", file=B, targets=T,
         old='''    return clause_clref(gd, a) !== nothing ||''',
         new='''    return true ||'''),
    dict(id="D1-19 PL_get_dbref names another type in its error", file=B, targets=T,
         old='''    PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)         # no blob, or one of another type: goto error''',
         new='''    PL_error(ld, ERR_TYPE, mk_sym(T, :reference), t)         # no blob, or one of another type: goto error'''),
    dict(id="D1-20 PL_get_dbref answers an erased clause", file=B, targets=T,
         old='''        if (clause.flags & CL_ERASED) == 0
            if foreignLocalClause''',
         new='''        if true
            if foreignLocalClause'''),
    dict(id="D1-21 PL_get_dbref says the reference is a record's", file=B, targets=T,
         old='''        return (DB_REF_CLAUSE, clause)''',
         new='''        return (DB_REF_RECORD, clause)'''),
    dict(id="D1-22 PL_get_clref does not tell an erased clause", file=B, targets=T,
         old='''    (clause.flags & CL_ERASED) != 0 && return (-1, clause)''',
         new='''    (clause.flags & CL_ERASED) != 0 && return (1, clause)'''),
    dict(id="D1-23 PL_get_clref answers 2 for a live clause", file=B, targets=T,
         old='''    return (1, clause)''',
         new='''    return (2, clause)'''),
    dict(id="D1-24 PL_get_clref answers true after its error", file=B, targets=T,
         old='''        PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)
        return (0, nothing)''',
         new='''        PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)
        return (1, nothing)'''),
    dict(id="D1-25 PL_get_clref raises no error", file=B, targets=T,
         old='''        PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)
        return (0, nothing)''',
         new='''        return (0, nothing)'''),
    # ---- assert/2, asserta/2, assertz/2
    dict(id="D1-26 assert/2 takes a bound second argument", file=K, targets=T,
         old='''    if !PL_is_variable(ld, t)
        return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 2, t)''',
         new='''    if false
        return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 2, t)'''),
    dict(id="D1-27 the uninstantiation error names the first argument", file=K, targets=T,
         old='''        return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 2, t)''',
         new='''        return PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 1, t)'''),
    dict(id="D1-28 assertz/2 adds at the start", file=K, targets=T,
         old="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, A2) !==\n",
         new="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, A2) !==\n"),
    dict(id="D1-29 asserta/2 adds at the end", file=K, targets=T,
         old="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, A2) !==\n",
         new="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, A2) !==\n"),
    dict(id="D1-30 assertz/2 does not unify the reference", file=K, targets=T,
         old="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, A2) !==\n",
         new="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, 0) !==\n"),
    dict(id="D1-31 asserta/2 does not unify the reference", file=K, targets=T,
         old="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, A2) !==\n",
         new="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, 0) !==\n"),
    dict(id="D1-32 assertz/2 does not check its second argument", file=K, targets=T,
         old=(
             "    mustBeVar(ld, A2) || return FFALSE\n"
             "    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, A2) !==\n"
         ),
         new="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_END, nothing, nothing, 0, A2) !==\n"),
    dict(id="D1-33 asserta/2 does not check its second argument", file=K, targets=T,
         old=(
             "    mustBeVar(ld, A2) || return FFALSE\n"
             "    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, A2) !==\n"
         ),
         new="    return if assert_term!(_query_gd(ld), ld, A1, 0, CL_START, nothing, nothing, 0, A2) !==\n"),
    dict(id="D1-40 assert/2 is not registered", file=K, targets=T,
         old='''    PL_extension("assert", 2, pl_assertz2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
''',
         new=''''''),
    # ---- '$record_clause'/4
    dict(id="D1-34 '$record_clause'/4 makes no reference", file=K, targets=T,
         old='''        if ref != 0
            @assert (clause.flags & CL_ERASED) == 0''',
         new='''        if false
            @assert (clause.flags & CL_ERASED) == 0'''),
    dict(id="D1-35 '$record_clause'/4 does not unify the reference", file=K, targets=T,
         old='''            return PL_unify_clref(gd, ld, ref, clause)''',
         new='''            return true'''),
    dict(id="D1-36 '$record_clause'/4 is the /3", file=K, targets=T,
         old='''    return record_clause(ld, A1, A2, A3, A4) ? FTRUE : FFALSE''',
         new='''    return record_clause(ld, A1, A2, A3, 0) ? FTRUE : FFALSE'''),
    dict(id="D1-37 '$record_clause'/4 does not check that the clause is live", file=K, targets=T,
         old='''            @assert (clause.flags & CL_ERASED) == 0''',
         new='''            nothing''',
         equivalent="the clause was added by assert_term! in the line before, so it cannot be erased (pl-comp.c:5166 asserts the "
                    "same)"),
    dict(id="D1-38 '$record_clause'/4 is not registered", file=K, targets=T,
         old=r'''    PL_extension("\$record_clause", 4, pl_record_clause4_va, PL_FA_VARARGS),
''',
         new=r''''''),
    dict(id="D1-39 '$record_clause'/4 gives the reference a source of its own", file=K, targets=T,
         old='''    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return record_clause''',
         new='''    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 1, PL__t0 + 3
    return record_clause'''),
    dict(id="D1-42 compiler_warnings/2 gets no clause reference", file=K, targets=T,
         old='''            PL_put_clref(gd, ld, cl, clause)''',
         new='''            nothing'''),
    # ---- erase/1
    dict(id="D1-50 erase/1 of an erased clause is not turned away", file=R, targets=T,
         old='''    r === nothing && return FFALSE
    type, ptr = r
    if type == DB_REF_CLAUSE                                    # CLAUSE: the erase branch of a clause''',
         new='''    type, ptr = r
    if type == DB_REF_CLAUSE                                    # CLAUSE: the erase branch of a clause'''),
    dict(id="D1-51 erase/1 retracts a static clause", file=R, targets=T,
         old='''    if (def.flags & P_DYNAMIC) == 0''',
         new='''    if false'''),
    dict(id="D1-52 the permission error has its arguments swapped", file=R, targets=T,
         old='''ERR_PERMISSION, mk_sym(T, :clause), mk_sym(T, :erase),''',
         new='''ERR_PERMISSION, mk_sym(T, :erase), mk_sym(T, :clause),'''),
    dict(id="D1-53 the permission error has the caller as context", file=R, targets=T,
         old='''ld, "erase", 1, "", ERR_PERMISSION,''',
         new='''ld, "", 0, "", ERR_PERMISSION,'''),
    dict(id="D1-54 erase/1 ignores the result of the retract (KILL row ev1v07 of test_event_swipl.jl: a listener vetoes the retract)", file=R,
         targets=T + [TEV],
         old='''    return retractClauseDefinition!(gd, ld, def, clause, true) ? FTRUE : FFALSE''',
         new='''    retractClauseDefinition!(gd, ld, def, clause, true)
    return FTRUE'''),
    dict(id="D1-55 erase/1 does not retract", file=R, targets=T,
         old='''    return retractClauseDefinition!(gd, ld, def, clause, true) ? FTRUE : FFALSE''',
         new='''    return FTRUE'''),
    dict(id="D1-56 erase/1 does not tell a clause reference from a record reference (KILL r65, r67 of test_record_swipl.jl)", file=R,
         targets=T + [TREC],
         old='''    if type == DB_REF_CLAUSE                                    # CLAUSE: the erase branch of a clause''',
         new='''    if true                                                     # CLAUSE: the erase branch of a clause'''),
    dict(id="D1-57 erase/1 is not registered", file=R, targets=T,
         old='''    PL_extension("erase", 1, pl_erase1_va, PL_FA_VARARGS),
''',
         new=''),
    # ---- clause/3, '$clause'/4, '$rule'/3 (D-0230 item 1; rows c01-c38; pl-comp.c unify_definition's bound branch, decompile_bindings!, clause_ndet)
    dict(id="D1-70 the bound head's module is not checked as a super module of the clause's", file=K, targets=T8,
         old='''(mm === nothing || !isSuperModule(gd.modules, m, mm)) && return false''',
         new='''(mm === nothing || !isSuperModule(gd.modules, mm, m)) && return false'''),
    dict(id="D1-71 a bound module qualifier that is no atom is not turned away", file=K, targets=T8,
         old='''                    a === nothing && return false       # !PL_get_atom(h, &a)
''',
         new=''''''),
    dict(id="D1-72 the bound head's qualifier is not stripped", file=K, targets=T8,
         old='''            _PL_get_arg(ld, 2, head, h)
        end
        unify_functor(ld, h, def, how) || return false''',
         new='''        end
        unify_functor(ld, h, def, how) || return false'''),
    dict(id="D1-73 the bound branch does not hand back the plain head", file=K, targets=T8,
         old='''        thehead != 0 && PL_put_term(ld, thehead, h)
        return true
''',
         new='''        return true
'''),
    dict(id="D1-74 the bound branch ignores the functor unify", file=K, targets=T8,
         old='''        unify_functor(ld, h, def, how) || return false
        thehead''',
         new='''        unify_functor(ld, h, def, how)
        thehead'''),
    dict(id="D1-75 the bindings list numbers its variables from 1", file=K, targets=T8,
         old='''        PL_unify_integer(ld, a, n) || return false''',
         new='''        PL_unify_integer(ld, a, n + 1) || return false'''),
    dict(id="D1-76 every binding names the first variable", file=K, targets=T8,
         old='''        PL_unify(ld, a, variables + n) || return false''',
         new='''        PL_unify(ld, a, variables) || return false'''),
    dict(id="D1-77 the bindings list is not closed", file=K, targets=T8,
         old='''    return PL_unify_nil(ld, tail)
end

# PORT: pl-comp.c decompile
''',
         new='''    return true
end

# PORT: pl-comp.c decompile
'''),
    dict(id="D1-78 the bindings list misses the last variable", file=K, targets=T8,
         old='''    for n in 0:(Int(clause.prolog_vars) - 1)''',
         new='''    for n in 0:(Int(clause.prolog_vars) - 2)'''),
    dict(id="D1-79 decompile! never builds the bindings", file=K, targets=T8,
         old='''        bindings != 0 &&
            (decompile_bindings!''',
         new='''        false &&
            (decompile_bindings!'''),
    dict(id="D1-80 an erased clause is answered by clause/3", file=K, targets=T8,
         old='''(PL__ac < 4 || foreignLocalClause(gd, ld, rcl)) &&''',
         new='''foreignLocalClause(gd, ld, rcl) &&'''),
    dict(id="D1-81 the erased clause is turned away at arity 3 only after the test moved", file=K, targets=T8,
         old='''(PL__ac < 4 || foreignLocalClause(gd, ld, rcl)) &&''',
         new='''(PL__ac < 3 || foreignLocalClause(gd, ld, rcl)) &&'''),
    dict(id="D1-82 an erased clause is never answered, '$clause'/4 included", file=K, targets=T8,
         old='''(PL__ac < 4 || foreignLocalClause(gd, ld, rcl)) &&''',
         new='''true &&'''),
    dict(id="D1-83 the by-reference decompile is unchecked", file=K, targets=T8,
         old='''                decompile!(ld, rcl, h, b, bindings) || return FFALSE    # decompile(clause, term, bindings)''',
         new='''                decompile!(ld, rcl, h, b, bindings)    # decompile(clause, term, bindings)'''),
    dict(id="D1-84 the by-reference branch treats every clause as a goal clause", file=K, targets=T8,
         old='''                if (rcl.flags & GOAL_CLAUSE) != 0
                    tmp = head''',
         new='''                if true
                    tmp = head'''),
    dict(id="D1-85 the by-reference unify of the definition is unchecked", file=K, targets=T8,
         old='''                    unify_definition(
                        gd, ld, gd.modules[contextModule(gd, ld, fr)], head, def, tmp, 0
                    ) ||
                        return FFALSE''',
         new='''                    unify_definition(
                        gd, ld, gd.modules[contextModule(gd, ld, fr)], head, def, tmp, 0
                    )'''),
    dict(id="D1-86 the by-reference head unify is unchecked", file=K, targets=T8,
         old='''                unify_head(gd, ld, tmp, h2) || return FFALSE
''',
         new='''                unify_head(gd, ld, tmp, h2)
'''),
    dict(id="D1-87 the by-reference body is the other side", file=K, targets=T8,
         old='''PL_unify(ld, body, (flags & IS_CLAUSE) != 0 ? b2 : term)''',
         new='''PL_unify(ld, body, (flags & IS_CLAUSE) == 0 ? b2 : term)'''),
    dict(id="D1-88 the enumeration does not unify the reference", file=K, targets=T8,
         old='''                rc2 = rc2 && (ref == 0 || PL_unify_clref(gd, ld, ref, clause))   # if ( rc2 && ref )''',
         new='''                rc2 = rc2                                       # if ( rc2 && ref )'''),
    dict(id="D1-89 the enumeration does not build the bindings", file=K, targets=T8,
         old='''            if decompile!(ld, clause, h, b, bindings)       # decompile(clause, term, bindings)''',
         new='''            if decompile!(ld, clause, h, b)       # decompile(clause, term, bindings)'''),
    dict(id="D1-90 clause/2 reads its third argument", file=K, targets=T8,
         old='''    PL__ac < 3 && (ref = 0)                                 # if ( CTX_ARITY < 3 ) ref = 0
''',
         new=''''''),
    dict(id="D1-91 clause/3 reads its fourth argument", file=K, targets=T8,
         old='''    PL__ac < 4 && (bindings = 0)                            # if ( CTX_ARITY < 4 ) bindings = 0
''',
         new=''''''),
    dict(id="D1-92 clause/3 is not registered", file=K, targets=T8,
         old='''    PL_extension(                                   # PRED_SHARE("clause", 3, clause, META|NDET|PL_FA_CREF) (D1)
        "clause", 3, pl_clauseva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
''',
         new=''''''),
    dict(id="D1-93 '$clause'/4 is not registered", file=K, targets=T8,
         old=r'''    PL_extension(                                   # PRED_SHARE("$clause", 4, clause, META|NDET|PL_FA_CREF) (D1)
        "\$clause", 4, pl_clauseva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
''',
         new=''''''),
    dict(id="D1-94 '$rule'/3 is not registered", file=K, targets=T8,
         old=r'''    PL_extension(                                   # PRED_SHARE("$rule", 3, rule, META|NDET|PL_FA_CREF) (D1)
        "\$rule", 3, pl_ruleva_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_CREF | PL_FA_VARARGS
    ),
''',
         new=''),
    dict(id="D1-95 the by-reference branch refuses a protected predicate no more (KILL sf80 of test_set_flag_swipl.jl, since F1b)", file=K, targets=T8 + ["test/core_lang/test_set_flag_swipl.jl"],
         old='''                protected_predicate(gd, ld, rcl.predicate) && return FFALSE
''',
         new=''''''),
    dict(id="D1-96 the by-reference clause type is not compared with the term's (KILL c39-c43 of test_clause_ref_swipl.jl: a unit clause whose head is a doubly nested `:-`/`=>`/`?=>` compound)",
         file=K, targets=T8,
         old='''                (rcl.flags & CLAUSE_TYPE_MASK) != hflags && return FFALSE
''',
         new=''''''),
    dict(id="D1-97 clause/3's reference is its body argument", file=K, targets=T8,
         old='''    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return clause_ndet(ld, A1, A2, A3, A4, PL__ac, PL__ctx, IS_CLAUSE)''',
         new='''    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 1, PL__t0 + 3
    return clause_ndet(ld, A1, A2, A3, A4, PL__ac, PL__ctx, IS_CLAUSE)'''),
    dict(id="D1-98 '$rule'/3's reference is its rule argument", file=K, targets=T8,
         old='''    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return clause_ndet(ld, A1, A2, A3, A4, PL__ac, PL__ctx, IS_RULE)''',
         new='''    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 1, PL__t0 + 3
    return clause_ndet(ld, A1, A2, A3, A4, PL__ac, PL__ctx, IS_RULE)'''),
    # ---- instance/2 (D-0230 piece (d); rows n01-n20; pl-rec.c instance, fixup_ssu); T: only test_clause_ref_swipl.jl calls instance/2
    dict(id="D1-100 instance/2 is not registered", file=R, targets=T,
         old='''    PL_extension("instance", 2, pl_instance2_va, PL_FA_VARARGS),
''',
         new=''),
    dict(id="D1-101 instance/2 does not turn an erased or no reference away", file=R, targets=T,
         old='''    r === nothing && return FFALSE                              # if ( !(ptr=PL_get_dbref(ref, &type)) )
    type, ptr = r
''',
         new='''    type, ptr = r
'''),
    dict(id="D1-102 instance/2 does not wrap a fact as Head :- true", file=R, targets=T,
         old='''    if (clause.flags & UNIT_CLAUSE) != 0
        decompile!(ld, clause, h, b) || return FFALSE
        t = PL_new_term_ref(ld)''',
         new='''    if false
        decompile!(ld, clause, h, b) || return FFALSE
        t = PL_new_term_ref(ld)'''),
    dict(id="D1-103 instance/2 does not fix up an SSU ?=> clause", file=R, targets=T,
         old='''    elseif (clause.flags & SSU_CHOICE_CLAUSE) != 0''',
         new='''    elseif false'''),
    dict(id="D1-104 fixup_ssu leaves out a clause without a cut", file=R, targets=T,
         old='''    return PL_unify(ld, in, out)
end''',
         new='''    return true
end'''),
    dict(id="D1-105 fixup_ssu finds the cut by inequality", file=R, targets=T,
         old='''sym_key(a) == gd.subclause_names.atom_cut''',
         new='''sym_key(a) != gd.subclause_names.atom_cut'''),
    dict(id="D1-106 fixup_ssu starts its guard at the cut itself", file=R, targets=T,
         old='''            g -= 1
            PL_put_term(ld, guard, g) || return false''',
         new='''            PL_put_term(ld, guard, g) || return false'''),
    dict(id="D1-107 fixup_ssu's guard loop runs one goal further", file=R, targets=T,
         old='''while (g -= 1) > guard ''',
         new='''while (g -= 1) >= guard '''),
    dict(id="D1-108 fixup_ssu does not conjoin the guard goals", file=R, targets=T,
         old='''                PL_cons_functor(ld, guard, comma, g, guard) || return false
''',
         new=''''''),
    dict(id="D1-109 fixup_ssu does not append the guard to the head", file=R, targets=T,
         old='''                PL_cons_functor(ld, head, comma, head, guard) || return false
''',
         new=''''''),
    dict(id="D1-110 fixup_ssu answers an SSU ?=> neck", file=R, targets=T,
         old='''clause_functor(ld, SSU_COMMIT_CLAUSE), head, body)''',
         new='''clause_functor(ld, SSU_CHOICE_CLAUSE), head, body)'''),
    dict(id="D1-111 fixup_ssu does not unify its answer", file=R, targets=T,
         old='''            return PL_unify(ld, out, res)''',
         new='''            return true'''),
    dict(id="D1-112 a fact's wrapper has another neck", file=R, targets=T,
         old='''_err_functor(ld, Symbol(":-"), 2), h, t) || return FFALSE''',
         new='''_err_functor(ld, Symbol("=>"), 2), h, t) || return FFALSE'''),
    dict(id="D1-113 a fact's body is false", file=R, targets=T,
         old='''PL_put_atom(ld, t, mk_sym(T, Symbol("true")))''',
         new='''PL_put_atom(ld, t, mk_sym(T, Symbol("false")))'''),
    dict(id="D1-114 a rule is answered as its head", file=R, targets=T,
         old='''        return PL_unify(ld, term, _rule_term(ld, clause, h, b)) ? FTRUE : FFALSE   # decompile(clause, term, 0)''',
         new='''        return PL_unify(ld, term, h) ? FTRUE : FFALSE   # decompile(clause, term, 0)'''),
    dict(id="D1-115 instance/2's term is its reference argument", file=R, targets=T,
         old='''    ref, term = PL__t0, PL__t0 + 1                              # term_t ref = A1, term = A2''',
         new='''    ref, term = PL__t0, PL__t0                                  # term_t ref = A1, term = A2'''),
    dict(id="D1-116 a fact's answer is not unified", file=R, targets=T,
         old='''        return PL_unify(ld, term, res) ? FTRUE : FFALSE         # PL_unify_term(term, PL_FUNCTOR, FUNCTOR_prove2, …)''',
         new='''        return FTRUE                                            # PL_unify_term(term, PL_FUNCTOR, FUNCTOR_prove2, …)'''),
    dict(id="D1-117 instance/2 answers a goal clause", file=R, targets=T,
         old='''    if (clause.flags & GOAL_CLAUSE) != 0 || !visibleClause(ld, clause, generation)''',
         new='''    if !visibleClause(ld, clause, generation)''',
         equivalent="no goal clause reaches instance/2: a goal clause (flags GOAL_CLAUSE, src/pl-comp.jl:3480, made only by i_metacall_clause, src/pl-wam.jl:4900) "
                    "belongs to no definition, so the only reader that hands out its blob is put_environment (src/pl-cont.jl:123, :132, lookup_clref of the "
                    "frame's clause, the `$cont$` of shift/1), and every frame between shift/1 and its reset/3 has FR_INRESET (set by reset/3 at "
                    "src/pl-wam.jl:3988; setNextFrameFlags, src/pl-incl.jl:2220-2224, does not clear it), so a control construct or call/N (N > 8) there "
                    "runs through '$meta_call'/1, never a goal clause (src/pl-wam.jl:4872-4875, pl-vmi.c:5529-5535); a callback clears the flag "
                    "(src/pl-wam.jl:2684) but shift/1 cannot pass a callback. The other PL_unify_clref/PL_put_clref callers hand out only clauses of a "
                    "definition (assert/2, asserta/2, assertz/2, '$record_clause'/4: src/pl-comp.jl:4261, :4275, :4313; clause/3 and the event, "
                    "transaction, wrap, trie and tabling producers). Probed against swipl 10.1.20 and the kernel, rows n21, n22 of test_clause_ref_swipl.jl "
                    "and 16 variants: the same answers, the continuation holds a '$meta_call'/3 system clause, never a goal clause. A reading argument "
                    "(D1F-EQUIV-1), not a row: no path puts a goal-clause blob in a term"),
    dict(id="D1-118 instance/2 does not test that the clause is visible (KILL the D1-118 testset of test_clause_ref_swipl.jl: a reload has erased the old clause)",
         file=R, targets=T,
         old='''    if (clause.flags & GOAL_CLAUSE) != 0 || !visibleClause(ld, clause, generation)''',
         new='''    if (clause.flags & GOAL_CLAUSE) != 0'''),
    dict(id="D1-119 instance/2 does not test the reference's type (KILL r73, r75 of test_record_swipl.jl)", file=R,
         targets=T + [TREC],
         old='''    if type != DB_REF_CLAUSE                                    # RECORD: the instance branch of a record''',
         new='''    if false                                                    # RECORD: the instance branch of a record'''),
    dict(id="D1-120 PL_get_recref names another type in its error (KILL r50, r51 of test_record_swipl.jl; the same slip in D1-19 hit this site, not PL_get_dbref's)",
         file=B, targets=[TREC],
         old='''    if ref === nothing                                          # !PL_get_blob(…) || type != &record_blob
        PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)''',
         new='''    if ref === nothing                                          # !PL_get_blob(…) || type != &record_blob
        PL_error(ld, ERR_TYPE, mk_sym(T, :reference), t)'''),
]
