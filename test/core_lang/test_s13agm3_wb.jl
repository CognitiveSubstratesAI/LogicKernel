# ORIGINAL: S13AGM3, S13AGM4 — white-box test of what the atom GC does beside upstream's sweep (src/pl-atom.jl, src/pl-inline.jl), on every
# term type:
#   * the check mode (`atoms.check_freed`): off, the sweep is upstream's (pl-atom.c destroyAtom: name `<reclaimed>`, the slot is reused);
#     on, a word of a freed atom is reported by name and its slot is not reused;
#   * the holders that forget a freed atom (`clear_atom_holders!`, `clearAtomSymbol!`, `_forget_atom_words!`, the argument `clear` of
#     `collectAtoms`) and pushVolatileAtom (pl-inline.h) on a hit of the word cache.
# None of it is visible to a swipl predicate: the values are read from the C code at the pin 18168e629eab, those of the check mode and of
# the caches are our own.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom sweep beside upstream's: src/pl-atom.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A3T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _A3_VALID = LK.ATOM_VALID_REFERENCE | LK.ATOM_RESERVED_REFERENCE

_a3_bytes(s::String) = Vector{UInt8}(codeunits(s))
_a3_sym(s::String) = lk_sym(_A3T, Symbol(s))
_a3_rec(atoms, w) = LK.fetchAtomArray(atoms, LK.indexAtom(w))
_a3_symbol(ld, w) = LK.atomSymbol(ld.atom_symbols, LK.indexAtom(w))

function _a3_engine()
    gd = LK.PL_global_data{_A3T}()
    return gd, LK.PL_local_data{_A3T}(gd)
end

"The word of a new atom named `name`: no reference, its symbol recorded, in the word cache of `ld`."
function _a3_atom(ld, name::String)
    w = LK._atom_word!(ld, _a3_sym(name))
    @test LK.indexAtom(w) >= ld.atoms.builtin
    @test (@atomic _a3_rec(ld.atoms, w).references) == _A3_VALID
    return w
end

"A blob of a type that is no text, without a reference: its term and its word."
function _a3_blob(ld, data::Vector{UInt8})
    b = LK.PL_new_blob(ld, data, length(data), LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "agm3_blob"))
    w = LK.blob_handle(b)
    LK.PL_unregister_atom(ld.atoms, w, ld)
    @test (@atomic _a3_rec(ld.atoms, w).references) == _A3_VALID
    return b, w
end

"Sweep with every atom marked but those of the words `ws` (a mark they have already stays); how many atoms were reclaimed."
function _a3_sweep!(atoms, ws, clear...)
    for i in (atoms.builtin):((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        a.atom in ws || LK.markAtom(atoms, a.atom)
    end
    invalid = LK.atom[]
    n = LK.collectAtoms(atoms, invalid, nothing, nothing, clear...)
    @test isempty(invalid)
    return n
end
_a3_clear(ld) = freed -> LK.clear_atom_holders!(ld.atoms, ld.atom_symbols, freed)

"The message of the system error `f` raises; `\"\"` if it raises none."
function _a3_error(f)::String
    try
        f()
    catch e
        e isa ErrorException || rethrow()
        return e.msg
    end
    return ""
end
"What `f()` prints on the `Serror` of the engine `ld` (`Sdprintf`)."
function _a3_serror(f, ld)::String
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
        LK.Sclose(s)
    end
    return buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
end
_a3_report(w, name::String) = "ERROR: system error: atom $(LK.indexAtom(w)) ('$name') is used after an atom collection has freed it"

@testset "check mode off: the sweep is upstream's (pl-atom.c destroyAtom)" begin
    _, ld = _a3_engine()
    atoms = ld.atoms
    @test !atoms.check_freed && !LK.atoms_t().check_freed           # off by default
    w = _a3_atom(ld, "agm3_off")
    rec = _a3_rec(atoms, w)
    @test _a3_sweep!(atoms, [w], _a3_clear(ld)) == 1
    @test String(copy(rec.name)) == "<reclaimed>" && rec.length == 0
    @test rec.type === LK.ATOM_TYPE_INVALID && (@atomic rec.references) == 0
    @test atoms.no_hole_before == LK.indexAtom(w)
    # a word of it is not reported
    @test LK.atomValue(atoms, w) === rec
    # the slot goes to the next new atom, and the word names that one
    high = @atomic atoms.highest
    @test LK.lookupAtom(atoms, _a3_bytes("agm3_off_next")) == w
    @test (@atomic atoms.highest) == high
    @test LK._atom_word!(ld, _a3_sym("agm3_off_next")) == w
    @test lk_eq(LK._atom_value(ld, w), _a3_sym("agm3_off_next"))

    # the handle of a freed blob is taken as it is
    b, bw = _a3_blob(ld, UInt8[1, 2, 3])
    @test _a3_sweep!(atoms, [bw], _a3_clear(ld)) == 1
    @test LK._atom_word!(atoms, ld.atom_symbols, b) == bw

    # dropping a reference of a freed atom warns, as upstream (pl-atom.c unregister_atom)
    @test _a3_serror(() -> LK.unregister_atom(atoms, _a3_rec(atoms, bw), ld), ld) ==
        "OOPS: PL_unregister_atom('<reclaimed>'): invalid atom\n" *
          "OOPS: PL_unregister_atom('<<invalid>>(0x$(string(bw; base=16)))'): -1 references\n"
end

@testset "check mode on: a word of a freed atom is reported by name, its slot is not reused" begin
    _, ld = _a3_engine()
    atoms = ld.atoms
    atoms.check_freed = true
    w = _a3_atom(ld, "agm3_on")
    u = _a3_atom(ld, "agm3_Ωmega")                                  # a wide atom: its name is code points
    @test _a3_rec(atoms, u).type === LK.ucs_atom
    b, bw = _a3_blob(ld, UInt8[4, 5, 6])
    live = _a3_atom(ld, "agm3_live")
    freed = [(w, "agm3_on"), (u, "agm3_Ωmega"), (bw, "<agm3_blob>")]
    ws = first.(freed)
    types = [_a3_rec(atoms, x).type for x in ws]
    @test all(x -> _a3_error(() -> LK.atomValue(atoms, x)) == "", ws)     # nothing is freed yet
    @test _a3_sweep!(atoms, ws, _a3_clear(ld)) == 3

    for (x, name) in freed
        rec = _a3_rec(atoms, x)
        report = _a3_report(x, name)
        @test LK.is_freed_atom(rec) && (@atomic rec.references) == LK.ATOM_DESTROY_REFERENCE
        @test _a3_error(() -> LK.atomValue(atoms, x)) == report
        @test _a3_error(() -> LK._atom_value(ld, x)) == report      # its symbol is gone, so the read comes to atomValue
        @test _a3_error(() -> LK.unregister_atom(atoms, rec)) == report
        # markAtom and unmarkAtoms pass it by
        @test LK.markAtom(atoms, x) === nothing
        @test (@atomic rec.references) == LK.ATOM_DESTROY_REFERENCE
        LK.unmarkAtoms(atoms)
        @test (@atomic rec.references) == LK.ATOM_DESTROY_REFERENCE
    end
    @test [_a3_rec(atoms, x).type for x in ws] == types
    # the blob branch of _atom_word!, from the table and from the engine; the symbol is not recorded again
    @test _a3_error(() -> LK._atom_word!(atoms, ld.atom_symbols, b)) ==
        _a3_report(bw, "<agm3_blob>")
    @test _a3_error(() -> LK._atom_word!(ld, b)) == _a3_report(bw, "<agm3_blob>")
    @test _a3_symbol(ld, bw) === nothing
    # an atom that was kept is not reported
    @test LK.atomValue(atoms, live) === _a3_rec(atoms, live)

    # no slot of a freed atom is given out: not by a new atom of the same text, not by a batch
    again = LK._atom_word!(ld, _a3_sym("agm3_on"))
    @test !(again in ws) && _a3_rec(atoms, again).type === LK.text_atom
    @test isdisjoint(LK.reserveAtomSlots(atoms, 4), LK.indexAtom.(ws))
    # the next sweep passes them by
    @test _a3_sweep!(atoms, ws, _a3_clear(ld)) == 0
    @test all(x -> LK.is_freed_atom(_a3_rec(atoms, x)), ws)

    # switched off: no report, and the slots do not come back
    atoms.check_freed = false
    @test LK.atomValue(atoms, w) === _a3_rec(atoms, w)
    @test !(LK.lookupAtom(atoms, _a3_bytes("agm3_after")) in ws)
    @test _a3_sweep!(atoms, ws, _a3_clear(ld)) == 0
end

@testset "is_freed_atom: the state of an atom freed in the check mode only" begin
    atoms = LK.do_init_atoms!(LK.atoms_t())
    a = _a3_rec(atoms, LK.lookupAtom(atoms, _a3_bytes("agm3_state")))
    for (ref, answer) in (
        (_A3_VALID, false), (_A3_VALID | UInt32(1), false),
        (_A3_VALID | LK.ATOM_MARKED_REFERENCE, false), (LK.ATOM_RESERVED_REFERENCE, false),
        (UInt32(0), false), (LK.ATOM_PRE_DESTROY_REFERENCE, false),
        (LK.ATOM_DESTROY_REFERENCE, true)
    )
        @atomic a.references = ref
        @test LK.is_freed_atom(a) == answer
        @test (_a3_error(() -> LK.check_freed_atom(a)) != "") == answer
    end
end

@testset "clearAtomSymbol!: one entry, no block is made for it" begin
    s = LK.atom_symbols{_A3T}()
    @test LK.clearAtomSymbol!(s, 1025) === nothing
    @test all(isnothing, s.blocks)
    for i in (1023, 1024, 1025, 2047)                               # 1024 is the first of its block, 2047 the last
        LK.setAtomSymbol!(s, i, _a3_sym("agm3_sym_$i"))
    end
    for i in (1024, 2047)
        @test LK.clearAtomSymbol!(s, i) === nothing
        @test LK.atomSymbol(s, i) === nothing
    end
    for i in (1023, 1025)
        @test lk_eq(LK.atomSymbol(s, i), _a3_sym("agm3_sym_$i"))
    end
end

@testset "clear_atom_holders!: the symbols go at once, each engine empties its own word cache" begin
    gd, ld = _a3_engine()
    atoms = ld.atoms
    ld2 = LK.PL_local_data{_A3T}(gd)
    @test ld2.atoms === atoms && ld2.atom_symbols === ld.atom_symbols
    gone = _a3_atom(ld, "agm3_gone")
    kept = _a3_atom(ld, "agm3_kept")
    @test LK._atom_word!(ld2, _a3_sym("agm3_gone")) == gone
    generation = @atomic atoms.freed_generation

    # nothing was freed: nothing is forgotten
    @test LK.clear_atom_holders!(atoms, ld.atom_symbols, LK.atom[]) === nothing
    @test (@atomic atoms.freed_generation) == generation
    @test _a3_sweep!(atoms, LK.word[], _a3_clear(ld)) == 0
    @test (@atomic atoms.freed_generation) == generation

    n, n2 = length(ld.atom_words), length(ld2.atom_words)
    @test _a3_sweep!(atoms, [gone], _a3_clear(ld)) == 1
    @test (@atomic atoms.freed_generation) == generation + 1
    @test _a3_symbol(ld, gone) === nothing
    @test lk_eq(_a3_symbol(ld, kept), _a3_sym("agm3_kept"))
    # the caches are not touched by the collector
    @test length(ld.atom_words) == n && length(ld2.atom_words) == n2
    @test ld.atom_words_generation == generation && ld2.atom_words_generation == generation

    # the slot goes to another atom, made without an engine (an engine takes the next slot of the batch it reserved, pl-atom.c reserveAtom);
    # the old text gets a new word in both engines, not the cached one
    @test LK.lookupAtom(atoms, _a3_bytes("agm3_heir")) == gone
    @test LK._atom_word!(ld, _a3_sym("agm3_heir")) == gone
    @test length(ld.atom_words) == 1 && ld.atom_words_generation == generation + 1
    @test lk_eq(LK._atom_value(ld, gone), _a3_sym("agm3_heir"))
    @test length(ld2.atom_words) == n2                              # the other engine has not looked anything up
    fresh = LK._atom_word!(ld2, _a3_sym("agm3_gone"))
    @test fresh != gone && String(_a3_rec(atoms, fresh).name[1:9]) == "agm3_gone"
    @test length(ld2.atom_words) == 1 && ld2.atom_words_generation == generation + 1
    @test LK._atom_word!(ld, _a3_sym("agm3_gone")) == fresh
    # a cache is emptied once for a collection
    @test LK._atom_word!(ld, _a3_sym("agm3_kept")) == kept
    @test length(ld.atom_words) == 3

    # an engine made after a collection starts with an empty cache of that generation
    ld3 = LK.PL_local_data{_A3T}(gd)
    @test ld3.atom_words_generation == @atomic atoms.freed_generation

    # by hand
    words = ld.atom_words
    ld.atom_words_generation = -1
    @test LK._forget_atom_words!(ld) === nothing
    @test ld.atom_words === words && isempty(words)
    @test ld.atom_words_generation == @atomic atoms.freed_generation
end

@testset "collectAtoms: `clear` gets the invalidated atoms before a slot is free" begin
    atoms = LK.do_init_atoms!(LK.atoms_t())
    ws = [LK.lookupAtom(atoms, _a3_bytes("agm3_clear_$i")) for i in 1:4]
    for w in ws
        LK.unregister_atom(atoms, _a3_rec(atoms, w))
    end
    hole = atoms.no_hole_before
    calls = Vector{UInt64}[]
    seen = Bool[]
    clear = function (freed)
        push!(calls, [a.atom for a in freed])
        for a in freed
            ref = @atomic a.references
            push!(seen, ref == LK.ATOM_DESTROY_REFERENCE && a.type === LK.text_atom)
        end
        push!(seen, atoms.no_hole_before == hole)
        return nothing
    end
    @test _a3_sweep!(atoms, ws[[1, 3]], clear) == 2
    @test calls == [ws[[1, 3]]]                                     # called once, in the order of the sweep
    @test seen == [true, true, true]
    @test atoms.no_hole_before == LK.indexAtom(ws[1])
    # called also when nothing was freed, and left out by default
    hole = atoms.no_hole_before
    @test _a3_sweep!(atoms, UInt64[], clear) == 0
    @test calls[2:end] == [UInt64[]]
    @test _a3_sweep!(atoms, ws[[2]]) == 1
    @test length(calls) == 2
end

@testset "pushVolatileAtom: the word of a cache hit outlives a collection (pl-inline.h)" begin
    _, ld = _a3_engine()
    atoms = ld.atoms
    a = _a3_sym("agm3_volatile")
    w = _a3_atom(ld, "agm3_volatile")
    rec = _a3_rec(atoms, w)
    builtin = LK._atom_word!(ld, _a3_sym("text"))
    @test LK.indexAtom(builtin) < atoms.builtin

    # directly: noted always, marked while a collection runs
    @atomic ld.atoms_unregistering = 0
    @test LK.pushVolatileAtom(ld, w) === nothing
    @test (@atomic ld.atoms_unregistering) == w && (@atomic rec.references) == _A3_VALID
    @atomic atoms.gc_active = true
    before = @atomic _a3_rec(atoms, builtin).references
    LK.pushVolatileAtom(ld, builtin)
    @test (@atomic ld.atoms_unregistering) == builtin
    @test (@atomic _a3_rec(atoms, builtin).references) == before
    LK.pushVolatileAtom(ld, w)
    @test (@atomic ld.atoms_unregistering) == w
    @test (@atomic rec.references) == _A3_VALID | LK.ATOM_MARKED_REFERENCE
    LK.unmarkAtoms(atoms)
    @atomic atoms.gc_active = false

    # a hit before the collection: the marks of the stacks reach it
    @atomic ld.atoms_unregistering = 0
    n = length(ld.atom_words)
    @test LK._atom_word!(ld, a) == w && length(ld.atom_words) == n
    @atomic atoms.gc_active = true
    LK.markAtomsOnStacks(ld)
    @test _a3_sweep!(atoms, [w], _a3_clear(ld)) == 0
    @test (@atomic rec.references) == _A3_VALID                               # kept, the mark is cleared

    # a hit after the stacks were marked: marked at once
    @atomic ld.atoms_unregistering = 0
    LK.markAtomsOnStacks(ld)
    @test !LK.ATOM_IS_MARKED(@atomic rec.references)
    @test LK._atom_word!(ld, a) == w && length(ld.atom_words) == n
    @test _a3_sweep!(atoms, [w], _a3_clear(ld)) == 0

    # neither: it is freed
    @atomic ld.atoms_unregistering = 0
    LK.markAtomsOnStacks(ld)
    @test _a3_sweep!(atoms, [w], _a3_clear(ld)) == 1
    @atomic atoms.gc_active = false
end

@testset "a hit of the word cache whose atom is not VALID is looked up again (row S13STREAMREF)" begin
    _, ld = _a3_engine()
    atoms = ld.atoms
    w = _a3_atom(ld, "agm3_stale")
    k = LK.sym_key(_a3_sym("agm3_stale"))
    @test ld.atom_words[k] == w
    @test _a3_sweep!(atoms, [w], _a3_clear(ld)) == 1
    LK._forget_atom_words!(ld)
    ld.atom_words[k] = w                        # the stale word under a current generation: the other thread's collection
    w2 = LK._atom_word!(ld, _a3_sym("agm3_stale"))
    @test LK.ATOM_IS_VALID(@atomic _a3_rec(atoms, w2).references)
    @test String(_a3_rec(atoms, w2).name[1:(_a3_rec(atoms, w2).length)]) == "agm3_stale"
    @test ld.atom_words[k] == w2
end
