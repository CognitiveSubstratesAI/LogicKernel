# ORIGINAL: S13BLOBREL — the `release` of the kernel's blob types, called by the atom collector (`pl_garbage_collect_atoms`,
# src/pl-fli.jl), on every term type. For each type: the blob goes with its object when nothing names it, both stay while something does,
# and the owner hands out a new blob afterwards.
#   * undo: pl-undo.c `release_undo_blob` (the reference of `save_undo` is given back as in cf6960c2)
#   * zipper: pl-zip.c `release_zipper` (`zipper.symbol` counts none; `GD->resources.DB` is forgotten)
#   * record: pl-dbref.c `release_record` (the record of a live reference stays in its list)
#   * clause: pl-dbref.c `release_clause_blob` (a live clause stays in its predicate; a freed one gives its source files back)
#   * closure: pl-wrap.c `release_closure` (a wrapper supervisor counts one, pl-wrap.c:379)
#   * trie: pl-trie.c `release_trie_ref`, `release_trie_value`, the loser of `trie_symbol`
# Not visible from Prolog: the expected values are read from the C files at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the release of the kernel's blob types: src/pl-fli.jl, src/pl-undo.jl, src/pl-zip.jl, src/pl-dbref.jl, src/pl-wrap.jl, src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BRT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _br_new()
    gd = LK.PL_global_data{_BRT}()
    ld = LK.PL_local_data{_BRT}(gd)
    ld.GD = gd
    return gd, ld
end

_br_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
_br_refs(ld, w) = LK.ATOM_REF_COUNT(@atomic _br_rec(ld, w).references)

"Whether the atom of the word `w` is still a valid one of the type `type`."
function _br_alive(ld, w::UInt64, type)::Bool
    a = _br_rec(ld, w)
    return LK.ATOM_IS_VALID(@atomic a.references) && a.type === type
end

"One collection, which ran."
function _br_collect!(gd, ld)
    @atomic ld.atoms_unregistering = 0
    # the scan goes AGC_LOCAL_MARGIN words above lTop (pl-gc.c markAtomsOnLocalStack): what a goal before left there would keep its atom
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    n = gd.atoms.gc
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == n + 1
    return nothing
end

"The word of the undo blob at the head of the undo list."
function _br_undo_head(ld)::UInt64
    w = ld.gstack[ld.undo_list]
    @test LK.isTermW(w)
    return ld.gstack[LK.valPtr(w) + 1]
end

_br_first() = LK.control_t{_BRT}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"Empty the undo list and its first list cell: the collector marks every cell below the top of the global stack, garbage too."
function _br_undo_clear!(ld)
    ld.gstack[LK.valPtr(ld.gstack[ld.undo_list]) + 1] = ld.atom_nil_w
    ld.gstack[ld.undo_list] = ld.atom_nil_w
    return nothing
end

"Call `'\$undo'(Goal)` for the atom named `name`; the word of that atom, which only the record holds."
function _br_undo!(ld, name::String)::UInt64
    s = lk_sym(_BRT, Symbol(name))
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, s)
    @test LK.pl_undo1_va(ld, t, 1, _br_first()) == LK.FTRUE
    LK.PL_close_foreign_frame(ld, fid)
    return LK._atom_word!(ld, s)
end

@testset "undo: the undo list holds the blob, then it goes with its record (pl-undo.c:78-85)" begin
    gd, ld = _br_new()
    goal = _br_undo!(ld, "s13blobrel_goal")
    u = _br_undo_head(ld)
    @test _br_refs(ld, u) == 0                          # cf6960c2: only the list names it
    @test _br_refs(ld, goal) == 1                       # the record's
    _br_collect!(gd, ld)
    @test _br_alive(ld, u, LK.undo_blob) && gd.undo_refs[1] isa LK.record
    _br_undo_clear!(ld)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, u, LK.undo_blob) && gd.undo_refs[1] === nothing
    @test !LK.ATOM_IS_VALID(@atomic _br_rec(ld, goal).references) || _br_refs(ld, goal) == 0
    _br_undo!(ld, "s13blobrel_next")                    # a new goal gets a new blob and a new number
    v = _br_undo_head(ld)
    @test _br_alive(ld, v, LK.undo_blob) && length(gd.undo_refs) == 2
    @test LK.undo_blob_record(gd, v) === gd.undo_refs[2]
end

@testset "undo: the schedule holds the blob until the goals are put in a list" begin
    gd, ld = _br_new()
    _br_undo!(ld, "s13blobrel_scheduled")
    u = _br_undo_head(ld)
    LK.push_undo(ld, ld.undo_list)
    _br_undo_clear!(ld)
    @test ld.undo_scheduled == [u] && _br_refs(ld, u) == 1
    _br_collect!(gd, ld)
    @test _br_alive(ld, u, LK.undo_blob) && gd.undo_refs[1] isa LK.record
    l = LK.PL_new_term_ref(ld)
    @test LK.put_scheduled_undo(gd, ld, l)
    @test isempty(ld.undo_scheduled) && _br_refs(ld, u) == 0
    _br_collect!(gd, ld)
    @test !_br_alive(ld, u, LK.undo_blob) && gd.undo_refs[1] === nothing
end

"Drop what `t` holds."
_br_drop!(ld, t) = LK.PL_put_atom(ld, t, lk_sym(_BRT, Symbol("[]")))

@testset "zipper: it goes with its blob; a held one stays, the resource database is forgotten (pl-zip.c:514-528)" begin
    gd, ld = _br_new()
    Z = LK.zipper{LK.PL_local_data{_BRT}}
    z, held, db = Z("p", UInt64(0), 0), Z("q", UInt64(0), 0), Z("r", UInt64(0), 0)
    ts = [LK.PL_new_term_ref(ld) for _ in 1:3]
    for (t, x) in zip(ts, (z, held, db))
        @test LK.unify_zipper(ld, t, x)
    end
    gd.resources_DB = db
    wz, wh, wd = z.symbol, held.symbol, db.symbol
    _br_collect!(gd, ld)                                # all three are held by their term reference
    @test all(w -> _br_alive(ld, w, LK.zipper_blob), (wz, wh, wd))
    @test z.path == "p" && gd.resources_DB === db
    _br_drop!(ld, ts[1])
    _br_collect!(gd, ld)
    @test !_br_alive(ld, wz, LK.zipper_blob) && gd.zippers[1] === nothing
    @test z.path === nothing                            # close_zipper ran
    @test gd.resources_DB === db                        # another zipper's release leaves it
    _br_drop!(ld, ts[3])
    _br_collect!(gd, ld)
    @test !_br_alive(ld, wd, LK.zipper_blob) && gd.zippers[3] === nothing
    @test gd.resources_DB === nothing
    @test _br_alive(ld, wh, LK.zipper_blob) && LK.get_zipper(ld, ts[2]) === held &&
        held.path == "q"
    n = Z("n", UInt64(0), 0)                            # a new zipper gets a new blob and a new number
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(ld, t, n)
    @test n.serial == 4 && LK.get_zipper(ld, t) === n
end

@testset "zipper: a blob over another registry does not close the zipper of the same number" begin
    gd, ld = _br_new()
    Z = LK.zipper{LK.PL_local_data{_BRT}}
    z, other = Z("p", UInt64(0), 0), Z("o", UInt64(0), 1)
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(ld, t, z)
    w = LK.lookupBlob(gd.atoms, LK._zipper_bytes(1), 8, LK.zipper_blob, other, ld)[1]
    LK.PL_unregister_atom(ld.atoms, w, ld)
    @test w == other.symbol && w != z.symbol            # PL_BLOB_NOCOPY without PL_BLOB_UNIQUE: two atoms
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.zipper_blob)
    @test gd.zippers[1] === z && z.path == "p" && LK.get_zipper(ld, t) === z
end

"A closure of `atom_length/2` in a new term reference: the closure, the predicate, the atom word and the reference."
function _br_closure(gd, ld)
    proc = LK.isCurrentProcedure(
        LK.sym_key(lk_sym(_BRT, :atom_length)), 2, LK.MODULE_system(gd)
    )
    def = proc.definition
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_closure(gd, ld, t, def, def.codes, def.codes_crefs)
    w = LK._atom_word!(ld, LK.PL_get_atom(ld, t))
    return LK.closure_of_word(gd, w), def, w, t
end

@testset "closure: it goes with its blob, the wrapped predicate stays (pl-wrap.c:89-97)" begin
    gd, ld = _br_new()
    n = length(gd.closure_refs)
    c, def, w, t = _br_closure(gd, ld)
    codes = def.codes
    LK.linger_always!(gd, c.def, LK.LINGER_FREE_CODES_PTR, codes)
    @test _br_refs(ld, w) == 0 && gd.closure_refs[n + 1] === c
    _br_collect!(gd, ld)                                # held by its term reference
    @test _br_alive(ld, w, LK.closure_blob) && LK.get_closure_predicate(gd, ld, t) === def
    @test c.def.lingering !== nothing
    _br_drop!(ld, t)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.closure_blob) && gd.closure_refs[n + 1] === nothing
    @test c.def.codes === c.def.code_data.virgin        # freeCodesDefinition(def, false)
    @test c.def.lingering === nothing                   # free_lingering(&def->lingering, GEN_MAX)
    @test def.codes === codes && c.supervisor === codes # the wrapped supervisor is not the closure's to free
    c2, _, w2, _ = _br_closure(gd, ld)                  # a new closure gets a new number
    @test c2.def.impl_foreign_function == n + 2 && LK.closure_of_word(gd, w2) === c2
end

@testset "closure: the wrapper supervisor holds it until it is freed (pl-wrap.c:379, :197)" begin
    gd, ld = _br_new()
    c, def, w, t = _br_closure(gd, ld)
    name = LK._atom_word!(ld, lk_sym(_BRT, :s13blobrel_wrapper))
    LK.PL_register_atom(gd.atoms, w)
    LK.PL_register_atom(gd.atoms, name)
    def.codes = LK.code[LK.S_CALLWRAPPER, LK.code(1), w, name]
    _br_drop!(ld, t)
    _br_collect!(gd, ld)
    @test _br_alive(ld, w, LK.closure_blob) && LK.closure_of_word(gd, w) === c
    LK.freeCodesDefinition!(gd, def, false, ld)         # the predicate is destroyed: its supervisor is freed
    @test _br_refs(ld, w) == 0
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.closure_blob) && LK.closure_of_word(gd, w) === nothing
end

@testset "closure: an unwrapped supervisor gives its atoms back when it no longer lingers (pl-supervisor.c:77, :107)" begin
    gd, ld = _br_new()
    c, def, w, t = _br_closure(gd, ld)
    name = LK._atom_word!(ld, lk_sym(_BRT, :s13blobrel_unwrapped))
    wrapper = LK.code[LK.S_CALLWRAPPER, LK.code(1), w, name]
    LK.PL_register_atom(gd.atoms, w)
    LK.PL_register_atom(gd.atoms, name)
    nrefs = _br_refs(ld, name)
    LK.freeSupervisor(gd, def, wrapper, true, ld)       # what unwrap_predicate/2 does with it
    cell = def.lingering
    @test cell.object.codes === wrapper                 # the block lingers with the clause references it may use
    gen = LK.global_generation(gd)
    LK.free_lingering!(def, gen, gd, ld)                # a frame of this generation may still run it
    @test def.lingering === cell && _br_refs(ld, w) == 1 && _br_refs(ld, name) == nrefs
    LK.free_lingering!(def, gen + 1, gd, ld)
    @test def.lingering === nothing && _br_refs(ld, w) == 0 &&
        _br_refs(ld, name) == nrefs - 1

    LK.PL_register_atom(gd.atoms, w)
    LK.PL_register_atom(gd.atoms, name)
    @atomic def.lingering = cell                                # a cell that comes back gives nothing back twice
    LK.free_lingering!(def, gen + 1, gd, ld)
    @test def.lingering === nothing && _br_refs(ld, w) == 1 && _br_refs(ld, name) == nrefs

    gd.halt_cleaning = LK.CLN_DATA                      # CLN_DATA frees at once
    LK.freeSupervisor(gd, def, wrapper, true, ld)
    gd.halt_cleaning = LK.CLN_NORMAL
    @test def.lingering === nothing && _br_refs(ld, w) == 0 &&
        _br_refs(ld, name) == nrefs - 1
    _br_drop!(ld, t)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.closure_blob) && LK.closure_of_word(gd, w) === nothing
end

@testset "record: it goes with its blob, the record stays in the database (pl-dbref.c:128-137)" begin
    gd, ld = _br_new()
    k = LK._atom_word!(ld, lk_sym(_BRT, :s13blobrel_key))
    ts = [LK.PL_new_term_ref(ld) for _ in 1:3]
    for i in 1:2
        @test LK.PL_put_int64_api(ld, ts[3], i)
        @test LK.PL_record_az(ld, k, ts[3], ts[i], LK.RECORDZ)
    end
    r1, r2 = (LK.recref_record(gd, LK.PL_get_atom(ld, ts[i])) for i in 1:2)
    w1, w2 = (LK._atom_word!(ld, LK.PL_get_atom(ld, ts[i])) for i in 1:2)
    @test _br_refs(ld, w1) == 0 && gd.record_refs == [r1, r2]
    _br_collect!(gd, ld)                                # held by their term references
    @test _br_alive(ld, w1, LK.record_blob) && _br_alive(ld, w2, LK.record_blob)
    _br_drop!(ld, ts[1])
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w1, LK.record_blob) && gd.record_refs[1] === nothing
    @test (r1.flags & LK.R_DBREF) == 0 && r1.record !== nothing
    @test r1.list.firstRecord === r1 && r1.next === r2
    @test _br_alive(ld, w2, LK.record_blob) && (r2.flags & LK.R_DBREF) != 0
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_recref(gd, ld, t, r1)             # a new blob gets a new number
    @test r1.serial == 3 && LK.recref_record(gd, LK.PL_get_atom(ld, t)) === r1
    @test (r1.flags & LK.R_DBREF) != 0
end

"A new clause of a predicate, asserted, with its reference in a new term reference: the clause, the atom word, the term reference."
function _br_clause(gd, ld, n)
    t = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_functor(ld, t, lk_sym(_BRT, :s13blobrel_p), 1)
    @test LK._PL_get_arg(ld, 1, t, a) && LK.PL_unify_int64(ld, a, n)
    cl = LK.assert_term!(gd, ld, t, LK.CL_END)
    @test cl isa LK.Clause
    LK.PL_put_clref(gd, ld, t, cl)
    return cl, LK._atom_word!(ld, LK.PL_get_atom(ld, t)), t
end

@testset "clause: it goes with its blob, the clause stays in its predicate (pl-dbref.c:65-76)" begin
    gd, ld = _br_new()
    n0 = length(gd.clause_refs)                         # the numbers the start of the database took
    c1, w1, t1 = _br_clause(gd, ld, 1)
    c2, w2, _ = _br_clause(gd, ld, 2)
    @test _br_refs(ld, w1) == 0 && length(gd.clause_refs) == n0 + 2
    @test gd.clause_refs[n0 + 1] === c1 && gd.clause_refs[n0 + 2] === c2
    _br_collect!(gd, ld)                                # held by their term references
    @test _br_alive(ld, w1, LK.clause_blob) && _br_alive(ld, w2, LK.clause_blob)
    _br_drop!(ld, t1)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w1, LK.clause_blob) && gd.clause_refs[n0 + 1] === nothing
    @test !haskey(gd.clause_serials, c1) && (c1.flags & LK.DBREF_CLAUSE) == 0
    @test c1.predicate.impl_clauses.first_clause.clause === c1
    @test _br_alive(ld, w2, LK.clause_blob) && gd.clause_serials[c2] == n0 + 2
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_clref(gd, ld, t, c1)              # a new blob gets a new number
    @test gd.clause_serials[c1] == n0 + 3 && LK.PL_get_clref(gd, ld, t) == (1, c1)
    @test (c1.flags & LK.DBREF_CLAUSE) != 0
end

"Whether `f()`, in a task of its own, waits for the lock `l`: it ends only after the lock is given back; then its answer."
function _br_waits(f, l)
    lock(l)
    t = Threads.@spawn f()
    waited = try
        timedwait(() -> istaskdone(t), 0.3) === :timed_out
    finally
        unlock(l)
    end
    return waited, fetch(t)
end

@testset "the registries: entries that do not move, one number for one object (S13BLOBREL5)" begin
    gd, ld = _br_new()
    @test gd.clause_refs isa LK.module_blocks && gd.record_refs isa LK.module_blocks
    @test gd.closure_refs isa LK.module_blocks
    n0 = length(gd.clause_refs)                         # the numbers the start of the database took
    c1, w1, t1 = _br_clause(gd, ld, 1)
    @test _br_waits(() -> LK._clause_serial!(gd, c1), gd.clause_refs.lock) == (true, n0 + 1)
    @test _br_waits(() -> LK.clause_serial(gd, c1), gd.clause_refs.lock) == (true, n0 + 1)
    gd.clause_refs[n0 + 1] = nothing                         # a release between the number and its atom
    @test LK._clause_serial!(gd, c1) == n0 + 2 && gd.clause_refs[n0 + 2] === c1
    @test LK._clause_serial!(gd, c1) == n0 + 2 && length(gd.clause_refs) == n0 + 2

    k = LK._atom_word!(ld, lk_sym(_BRT, :s13blobrel_key))
    v, t = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_put_int64_api(ld, v, 1) && LK.PL_record_az(ld, k, v, t, LK.RECORDZ)
    r = LK.recref_record(gd, LK.PL_get_atom(ld, t))
    @test _br_waits(() -> LK._record_serial!(gd, r), gd.record_refs.lock) == (true, 1)
    gd.record_refs[1] = nothing
    @test LK._record_serial!(gd, r) == 2 && gd.record_refs[2] === r
end

@testset "clause: freed while it has a reference, its blob's release finishes it (pl-proc.c:1767, pl-dbref.c:72)" begin
    gd, ld = _br_new()
    c, w, t = _br_clause(gd, ld, 1)
    sf = LK.lookupSourceFile(gd, lk_sym(_BRT, :s13blobrel_file), true)
    n = (@atomic sf.references)
    LK.acquireSourceFile(sf)
    c.source_no = c.owner_no = sf.index
    LK.freeClause!(gd, c, ld)
    @test (c.flags & LK.DBREF_ERASED_CLAUSE) != 0 && (@atomic sf.references) == n + 1
    _br_drop!(ld, t)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.clause_blob) && (@atomic sf.references) == n
end

@testset "clause: a queue holds its atom until the entry goes (pl-tabling.c:10195, :10260, :10290)" begin
    gd, ld = _br_new()
    IN = LK.idg_node{_BRT}
    tr = LK.trie_create(_BRT)
    child = LK.idg_new(ld, tr)::IN
    m = LK.idg_mdep{_BRT, IN}(
        LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, child, Int[], 0, nothing
    )
    cs = [_br_clause(gd, ld, i) for i in 1:3]
    ws = [c[2] for c in cs]
    for (i, (_, _, t)) in enumerate(cs)
        ans = LK.get_mono_answer(ld, t)
        @test ans == -Int(ws[i])
        @test LK.mdep_queue_answer(ld, m, ans) === (i > 1)
        _br_drop!(ld, t)
    end
    _br_collect!(gd, ld)
    @test all(w -> _br_alive(ld, w, LK.clause_blob) && _br_refs(ld, w) == 1, ws)
    @test all(a -> LK.mono_answer_live(gd, tr, a), m.queue)
    LK.mdep_empty_queue(ld, m, 1)                       # the first entry only
    @test m.queue == [-Int(ws[2]), -Int(ws[3])] && _br_refs.(Ref(ld), ws) == [0, 1, 1]
    _br_collect!(gd, ld)
    @test [_br_alive(ld, w, LK.clause_blob) for w in ws] == [false, true, true]
    LK.mdep_empty_queue(ld, m, 1)
    LK.dep_free_queue(ld, m.queue)
    @test isempty(m.queue) && _br_refs(ld, ws[2]) == 0 && _br_refs(ld, ws[3]) == 0
    _br_collect!(gd, ld)
    @test !any(w -> _br_alive(ld, w, LK.clause_blob), ws)
end

# swipl 11.1.0 prints [[1,2],[1,2],[1,2,3,4],[1,2,3,4],[1,3,4,5]]: an assert into a monotonic dynamic predicate queues its clause on the
# lazy table; a clause that is not queued (get_mono_answer, pl-tabling.c:11305) is not in the table's next answers.
@testset "clause: a lazy monotonic table gets the clauses asserted since (get_mono_answer)" begin
    gd, ld = _br_new()
    f = joinpath(mktempdir(), "s13tgthold_mono.pl")
    write(
        f,
        """
        :- dynamic((q/1) as monotonic).
        :- table (p/1) as (monotonic,lazy).
        :- table (r/1) as (monotonic).
        q(1).
        q(2).
        p(X) :- q(X).
        r(X) :- q(X).
        all(G, X, S) :- findall(X, G, L), msort(L, S).
        t :- all(p(X1), X1, S0), all(r(X2), X2, Q0), assertz(q(3)), assertz(q(4)),
             all(p(X3), X3, S1), all(r(X4), X4, Q1), assertz(q(5)), retract(q(2)), all(p(X5), X5, S2),
             [S0,Q0,S1,Q1,S2] == [[1,2],[1,2],[1,2,3,4],[1,2,3,4],[1,3,4,5]].
        """
    )
    @test LK.load_file!(gd, ld, f)[1] === :ok
    @test length(LK.query_answers(ld, lk_sym(_BRT, :t); limit=1)) == 1
end

"A key atom of a trie's node: the word of the new atom `name`, registered once."
function _br_key(ld, name::String)::UInt64
    w = LK._atom_word!(ld, LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name))))
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin && _br_refs(ld, w) == 1
    return w
end

_br_valid(ld, w) = LK.ATOM_IS_VALID(@atomic _br_rec(ld, w).references)

"A trie held by a new term reference only, with one node whose key atom only the node holds: the trie, the term reference, its symbol, the key."
function _br_trie(gd, ld, name::String)
    tr = LK.trie_create(_BRT)
    t = LK.PL_new_term_ref(ld)
    w = LK.trie_symbol(gd, tr)
    @test LK.unify_trie(gd, ld, t, tr)
    LK.PL_unregister_atom(ld.atoms, w, ld)              # as trie_new/1: the reference of `trie_symbol`'s lookup
    k = _br_key(ld, name)
    nid = LK.insert_child(tr, 1, k, ld)
    LK.set_trie_value_word(gd, tr, nid, LK.MONO_INDEX_VALUE, ld)
    LK.PL_unregister_atom(ld.atoms, k)
    @test _br_refs(ld, w) == 0 && _br_refs(ld, k) == 1
    return tr, t, w, k
end

@testset "trie: it goes with its atom, its key atom is given back; a held one stays (pl-trie.c release_trie_ref)" begin
    gd, ld = _br_new()
    tr1, t1, w1, k1 = _br_trie(gd, ld, "s13blobrel_key1")
    tr2, _, w2, k2 = _br_trie(gd, ld, "s13blobrel_key2")
    n1, n2 = tr1.serial, tr2.serial
    _br_collect!(gd, ld)                                # held by their term references
    @test _br_alive(ld, w1, LK.trie_blob) && _br_alive(ld, w2, LK.trie_blob)
    @test tr1.magic == LK.TRIE_MAGIC && LK.trie_entry(gd.tries, n1) === tr1
    _br_drop!(ld, t1)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w1, LK.trie_blob) && tr1.magic == LK.TRIE_CMAGIC
    @test LK.trie_entry(gd.tries, n1) === nothing && _br_refs(ld, k1) == 0
    _br_collect!(gd, ld)
    @test !_br_valid(ld, k1)
    @test _br_alive(ld, w2, LK.trie_blob) && tr2.magic == LK.TRIE_MAGIC
    @test LK.trie_entry(gd.tries, n2) === tr2 && _br_refs(ld, k2) == 1
end

@testset "trie: a node's trie with a symbol goes with its atom, one without is destroyed at once (pl-trie.c release_trie_value)" begin
    gd, ld = _br_new()
    bare = LK.trie_create(_BRT)
    n = LK.trie_serial!(gd, bare)
    LK.release_trie_value(gd, bare, ld)
    @test bare.magic == LK.TRIE_CMAGIC && LK.trie_entry(gd.tries, n) === nothing

    tr = LK.trie_create(_BRT)
    w = LK.trie_symbol(gd, tr)                          # the node's reference
    @test _br_refs(ld, w) == 1
    @atomic ld.atoms_unregistering = 0
    LK.release_trie_value(gd, tr, ld)
    @test _br_refs(ld, w) == 0 && tr.magic == LK.TRIE_MAGIC
    @test LK.trie_entry(gd.tries, tr.serial) === tr
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.trie_blob) && tr.magic == LK.TRIE_CMAGIC
    @test LK.trie_entry(gd.tries, tr.serial) === nothing

    table = LK.trie_create(_BRT)                        # an answer table's struct is freed through `free_trie_struct`
    m = LK.trie_serial!(gd, table)
    table.registry = gd.tries                           # as the maker of an answer table sets it (pl-tabling.jl, `get_answer_table`)
    LK.free_trie_struct(table, table.alloc_pool)
    @test LK.trie_entry(gd.tries, m) === nothing
end

@testset "trie: PL_free_blob destroys it, its atom goes at the next collection (pl-fli.c PL_free_blob)" begin
    gd, ld = _br_new()
    tr, t, w, k = _br_trie(gd, ld, "s13blobrel_key3")
    @test LK.PL_free_blob(ld, w) === true
    @test tr.magic == LK.TRIE_CMAGIC && LK.trie_entry(gd.tries, tr.serial) === nothing
    @test LK.trie_of_word(gd, w) === nothing && _br_refs(ld, k) == 0
    @test LK.PL_free_blob(ld, w) === false              # no data any more
    _br_drop!(ld, t)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w, LK.trie_blob)
end

@testset "trie: the atom of the thread that came second does not destroy the trie (pl-trie.c trie_symbol)" begin
    gd, ld = _br_new()
    tr, _, w, k = _br_trie(gd, ld, "s13blobrel_key4")
    bytes = LK._trie_bytes(tr.serial)
    w2, _ = LK.lookupBlob(gd.atoms, bytes, length(bytes), LK.trie_blob)
    @test w2 != w && _br_refs(ld, w2) == 1
    @test LK._trie_symbol_set!(gd, tr, w2) == w && tr.symbol == w
    x = LK.atomValue(gd.atoms, w2)
    @test x.length == 0 && isempty(x.name) && LK.trie_of_word(gd, w2) === nothing
    @test _br_refs(ld, w2) == 0 && _br_refs(ld, w) == 0
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w2, LK.trie_blob) && _br_alive(ld, w, LK.trie_blob)
    @test tr.magic == LK.TRIE_MAGIC && LK.trie_entry(gd.tries, tr.serial) === tr
    @test _br_refs(ld, k) == 1
end

@testset "trie: a copy of the database keeps the numbers, an emptied entry stays empty" begin
    gd, _ = _br_new()
    a, b = LK.trie_create(_BRT), LK.trie_create(_BRT)
    na, nb = LK.trie_serial!(gd, a), LK.trie_serial!(gd, b)
    LK.trie_destroy(gd, a)
    gd2 = deepcopy(gd)
    @test length(gd2.tries) == length(gd.tries) == nb
    @test LK.trie_entry(gd2.tries, na) === nothing
    @test_throws TypeError gd2.tries[na]
    y = LK.trie_entry(gd2.tries, nb)
    @test y !== nothing && y !== b && y.serial == nb
end

# The clause is asserted by hand and given to the trie as `compile_trie` does. A space factor above the code size makes every retract due
# for a clause GC; in a boot session no collector thread is started, so the request is the engine's pending signal.
"Give `tr` a compiled clause, held by the trie only: the clause and its atom word."
function _br_compiled!(gd, ld, tr, n)
    cl, w, t = _br_clause(gd, ld, n)
    LK.PL_register_atom(gd.atoms, w)
    tr.clause = w
    cref = cl.predicate.impl_clauses.first_clause
    while cref.clause !== cl
        cref = cref.next
    end
    tr.clause_cref = cref
    _br_drop!(ld, t)
    return cl, w
end

@testset "trie: the clause of a compiled trie is retracted; the clause GC is asked for, also from an atom GC (pl-trie.c:274, pl-proc.c:2623)" begin
    gd, ld = _br_new()
    gd.bootsession = true
    gd.clauses_cgc_space_factor = typemax(Int)
    tr1, t1, w1, _ = _br_trie(gd, ld, "s13blobrel_key5")
    c1, a1 = _br_compiled!(gd, ld, tr1, 1)
    tr2, _, _, _ = _br_trie(gd, ld, "s13blobrel_key6")
    c2, a2 = _br_compiled!(gd, ld, tr2, 2)
    _br_drop!(ld, t1)
    _br_collect!(gd, ld)
    @test !_br_alive(ld, w1, LK.trie_blob) && tr1.clause == 0 && tr1.clause_cref === nothing
    @test (c1.flags & LK.CL_ERASED) != 0 && _br_refs(ld, a1) == 0
    # `retract_clause` asks from the sweep (pl-proc.c): the engine's signal, no collector thread in a boot session
    @test gd.clauses_erased_size > 0 && LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
    LK.clearGcSignal!(ld, LK.SIG_CLAUSE_GC)
    @test !LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
    @test (c2.flags & LK.CL_ERASED) == 0 && tr2.clause == a2
    LK.trie_destroy(gd, tr2, ld)
    @test (c2.flags & LK.CL_ERASED) != 0 && tr2.clause == 0 && _br_refs(ld, a2) == 0
    @test LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
end
