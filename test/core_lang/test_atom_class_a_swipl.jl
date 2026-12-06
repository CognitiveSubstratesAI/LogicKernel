# ORIGINAL: SURGE-S7's gate — the class-A functions of pl-atom.c (src/pl-atom.jl: ATOM_REF_COUNT, sizeof_atom, tracking, is_volatile_atom, atom_space, struct Match with stringMatch and compareMatch; src/pl-fli.jl: `$atom_references/2` and `$atom_hashstat/2`; src/os/pl-text.jl: is_identifier_text); upstream has no such test.
# test/core_lang/test_atom_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type; the table-only rows use a
# fresh `do_init_atoms!(atoms_t())`).
#
# EXPECTED VALUES. HAND-WRITTEN, from pl-atom.c at the pin (each row's comment names the C lines it follows). Nothing
# was run when the file was written, so swipl was not asked. `'$atom_references'(A, N)` and `'$atom_hashstat'(I, N)`
# answer with swipl's own run-time counts (they depend on what swipl's boot created), so a swipl value would be no
# expected value for the kernel's table: the rows read the kernel's table against counts computed in the test by a
# second route. Where swipl can answer (is_identifier_text: the unquoted-atom rule of `writeq/1`), the gate's operator may add the oracle.
#   * `$atom_references/2`: pl-atom.c `PRED_IMPL("$atom_references", 2, atom_references, 0)`:
#       `if (PL_get_atom_ex(A1, &atom)) { Atom ap = atomValue(atom); return PL_unify_integer(A2, ATOM_REF_COUNT(ap->references)); }`.
#     A built-in atom has count 0 (registerBuiltinAtoms: VALID | RESERVED), a new atom 1 (lookupBlob: `a->references = 1 | VALID | RESERVED`).
#   * `$atom_hashstat/2`: pl-atom.c `pl_atom_hashstat(term_t idx, term_t n)`: `PL_get_integer(idx, &i)`, `i >= 0 && i < buckets`,
#     the length of the chain `table[i]`; the sum over all buckets is the number of chained atoms.
#   * is_volatile_atom: `index >= GD->atoms.builtin` and `!p->references`.
#   * atom_space: `array = (2<<MSB(highest)) * sizeof(struct atom)` + `buckets * sizeof(Atom)` + the `length` of every valid atom.
#   * compareMatch: `strcmp(stringMatch(m1), stringMatch(m2))`, compared by sign (C leaves the magnitude open);
#     a byte is an unsigned char.
#   * tracking: the atom is a text atom and its name `strcmp`s equal to `t_tracking`.
#   * is_identifier_text: `f_is_prolog_atom_start` of the first, `f_is_prolog_identifier_continue` of the others, per encoding.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-atom.jl, src/pl-fli.jl, src/os/pl-text.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(db, t)` — the value `i` is term reference `t + i - 1`."
function _s7_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db, t
end

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _s7_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

"Whether `f` is `name(args...)`: the functor name and the children after the head, by name or value."
function _s7_is_error(f, name::Symbol, args...)
    f === nothing && return false
    lk_name(child(f, 1)) == name || return false
    for (i, a) in enumerate(args)
        c = child(f, i + 1)
        if a isa Symbol
            lk_name(c) == a || return false
        else
            lk_value(c) == a || return false
        end
    end
    return true
end

"A fresh atom table, as a database's (`do_init_atoms!`)."
_s7_table() = LK.do_init_atoms!(LK.atoms_t())

"The bytes of `s` (its UTF-8 code units)."
_s7_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))

"How many atoms the hash table's chains hold."
function _s7_chained(atoms)
    n = 0
    for a in atoms.table.table
        while a !== nothing
            n += 1
            a = a.next
        end
    end
    return n
end

"The length of the chain of bucket `i` (0-based), walked from the table."
function _s7_chain_length(atoms, i::Int)
    n = 0
    a = atoms.table.table[i + 1]
    while a !== nothing
        n += 1
        a = a.next
    end
    return n
end

"`\$atom_hashstat(Index, N)` on `ld`: `(result, N or nothing)`; the term references are reset after the call."
function _s7_hashstat(ld, idx::_R)
    t = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, t + 1, idx, pvm)
    LK.putSlotValue!(ld, t + 2, _rv(1), pvm)
    rc = LK.pl_atom_hashstat(ld, t, t + 1)
    n = rc == LK.FTRUE ? lk_value(lk_answer(ld, t + 1)) : nothing
    LK.PL_reset_term_refs(ld, t)
    return rc, n
end

@testset "\$atom_references/2: the reference count of an atom" begin
    # pl-atom.c: ATOM_REF_COUNT(ap->references). A built-in atom: 0 (registerBuiltinAtoms); a new atom: 1 (lookupBlob).
    db, t = _s7_engine(_R[_rs("true"), _rv(1), _rs("s7fresh_atom"), _rv(2)])
    ld = db.ld
    @test LK.atom_references(ld, t, t + 1)
    @test lk_value(lk_answer(ld, t + 1)) == 0
    @test ld.exception_term == 0
    @test LK.atom_references(ld, t + 2, t + 3)
    @test lk_value(lk_answer(ld, t + 3)) == 1
    @test ld.exception_term == 0

    # the count is read through the state mask: the state bits of the atom's word are not part of it
    w = LK.lookupAtom(ld.atoms, _s7_bytes("s7fresh_atom"))
    a = LK.atomValue(ld.atoms, w)
    @test a.references & LK.ATOM_STATE_MASK != 0
    @test LK.ATOM_REF_COUNT(a.references) == 1
    a.references += UInt32(2)
    t2 = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, t2 + 1, _rs("s7fresh_atom"), pvm)
    LK.putSlotValue!(ld, t2 + 2, _rv(3), pvm)
    @test LK.atom_references(ld, t2, t2 + 1)
    @test lk_value(lk_answer(ld, t2 + 1)) == 3

    # an integer: false, with type_error(atom, 1); an unbound variable: instantiation_error (PL_get_atom_ex)
    db2, u = _s7_engine(_R[_rg(Int64(1)), _rv(1)])
    @test !LK.atom_references(db2.ld, u, u + 1)
    @test _s7_is_error(_s7_formal(db2.ld), :type_error, :atom, Int64(1))
    v = LK.PL_new_term_ref(db2.ld)
    @test !LK.atom_references(db2.ld, v, u + 1)
    f = _s7_formal(db2.ld)
    @test f !== nothing && lk_name(f) == :instantiation_error

    # the wrapper answers as the body does
    db3, r = _s7_engine(_R[_rs("true"), _rv(1)])
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_atom_references2_va(db3.ld, r, 2, ctx) == LK.FTRUE
    @test lk_value(lk_answer(db3.ld, r + 1)) == 0
    db4, s = _s7_engine(_R[_rg(Int64(1)), _rv(1)])
    @test LK.pl_atom_references2_va(db4.ld, s, 2, ctx) == LK.FFALSE
    _s7_formal(db4.ld)

    # registered after `blob/2`, as upstream's table orders them (pl-atom.c BeginPredDefs(atom))
    names = String[e.predicate_name for e in LK.PL_predicates_from_atom]
    i1 = findfirst(==("blob"), names)
    i2 = findfirst(==("\$atom_references"), names)
    @test i1 !== nothing && i2 !== nothing && i2 == i1 + 1
    e = LK.PL_predicates_from_atom[i2]
    @test e.arity == 2 && e.function_ === LK.pl_atom_references2_va
    @test e.flags & LK.PL_FA_VARARGS != 0
end

@testset "\$atom_hashstat/2: the length of a bucket's chain" begin
    db, _ = _s7_engine(_R[_rv(1)])
    ld = db.ld
    atoms = ld.atoms
    buckets = atoms.table.buckets
    @test buckets >= 1024 && count_ones(buckets) == 1                 # a power of two: the hash is masked
    # THE SUM over the buckets 0 .. buckets-1 is the number of chained atoms (a second route: the table's own walk)
    total = 0
    for i in 0:(buckets - 1)
        rc, n = _s7_hashstat(ld, _rg(Int64(i)))
        @test rc == LK.FTRUE
        total += n
    end
    @test total == _s7_chained(atoms)
    @test total > 1000                                                  # non-vacuous: the built-ins are chained

    # a new atom is in the chain of its bucket (`hash & (buckets - 1)`), which is non-empty now
    w = LK.lookupAtom(atoms, _s7_bytes("s7hashstat_atom"))
    a = LK.atomValue(atoms, w)
    i = Int(a.hash_value & UInt32(buckets - 1))
    rc, n = _s7_hashstat(ld, _rg(Int64(i)))
    @test rc == LK.FTRUE && n >= 1 && n == _s7_chain_length(atoms, i)
    @test _s7_chained(atoms) == total + 1

    # out of range or not an integer: failure (`i < 0 || i >= buckets`, PL_get_integer)
    @test _s7_hashstat(ld, _rg(Int64(-1)))[1] == LK.FFALSE
    @test _s7_hashstat(ld, _rg(Int64(buckets)))[1] == LK.FFALSE
    @test _s7_hashstat(ld, _rg(Int64(buckets + 5)))[1] == LK.FFALSE
    @test _s7_hashstat(ld, _rs("a"))[1] == LK.FFALSE
    @test _s7_hashstat(ld, _rv(2))[1] == LK.FFALSE
    rc, n = _s7_hashstat(ld, _rg(Int64(buckets - 1)))                  # the last bucket is in range
    @test rc == LK.FTRUE && n == _s7_chain_length(atoms, buckets - 1)

    # registered in the FRG table before `$garbage_collect`/1 (pl-ext.c:167-168)
    names = String[e.predicate_name for e in LK.foreigns]
    i1 = findfirst(==("\$atom_hashstat"), names)
    i2 = findfirst(==("\$garbage_collect"), names)
    @test i1 !== nothing && i2 !== nothing && i1 + 1 == i2
    e = LK.foreigns[i1]
    @test e.arity == 2 && e.function_ === LK.pl_atom_hashstat && e.flags == 0x00
end

@testset "is_volatile_atom: a candidate for AGC" begin
    atoms = _s7_table()
    @test atoms.builtin > 1000
    # pl-atom.c: `index >= GD->atoms.builtin` and `!p->references`
    nil = LK.builtin_atom("nil")
    @test !LK.is_volatile_atom(atoms, nil)                              # built-in: never, with or without references
    LK.atomValue(atoms, nil).references = UInt32(0)
    @test !LK.is_volatile_atom(atoms, nil)
    w = LK.lookupAtom(atoms, _s7_bytes("s7volatile"))
    @test LK.indexAtom(w) >= atoms.builtin
    @test !LK.is_volatile_atom(atoms, w)                                # references 1 | state bits
    a = LK.atomValue(atoms, w)
    a.references = UInt32(1)                                            # a count and no state bit: `!references` is false
    @test !LK.is_volatile_atom(atoms, w)
    a.references = UInt32(0)
    @test LK.is_volatile_atom(atoms, w)
end

@testset "atom_space: the bytes the atom table holds" begin
    atoms = _s7_table()
    @test LK.sizeof_atom == 48                                          # 8+8+4+4+8+8+8 on a 64-bit machine
    # the C formula, computed by a second route over the table
    function want(atoms)
        array = (2 << LK.MSB(atoms.highest)) * 48
        table = atoms.table.buckets * 8
        data = 0
        for index in 1:(atoms.highest - 1)
            a = LK.fetchAtomArray(atoms, index)
            LK.ATOM_IS_VALID(a.references) && (data += a.length)
        end
        return array + table + data
    end
    s0 = LK.atom_space(atoms)
    @test s0 == want(atoms)
    @test s0 > atoms.table.buckets * 8                                    # non-vacuous: the array and the names are in it too
    w = LK.lookupAtom(atoms, _s7_bytes("s7space"))                       # 7 bytes
    @test LK.atom_space(atoms) == s0 + 7
    @test LK.atom_space(atoms) == want(atoms)
    w2 = LK.lookupAtom(atoms, _s7_bytes("s7space"))                      # found again: no growth
    @test w2 == w && LK.atom_space(atoms) == s0 + 7
    a = LK.atomValue(atoms, w)
    a.references = UInt32(0)                                             # not valid: its name is not counted
    @test LK.atom_space(atoms) == s0
    @test LK.atom_space(atoms) == want(atoms)
end

@testset "compareMatch, stringMatch: the qsort order of atom completions" begin
    atoms = _s7_table()
    mb(bytes::Vector{UInt8}) = LK.Match(LK.atomValue(atoms, LK.lookupAtom(atoms, bytes)), length(bytes))
    m(s::String) = mb(_s7_bytes(s))
    # (m1, m2, the sign of strcmp)
    rows = Tuple{LK.Match, LK.Match, Int}[
        (m("abc"), m("abd"), -1), (m("abd"), m("abc"), 1), (m("abc"), m("abc"), 0),
        (m("a"), m("ab"), -1), (m("ab"), m("a"), 1), (m(""), m("a"), -1),
        (m("Z"), m("a"), -1),                                           # 'Z' is 90, 'a' is 97
        (mb(UInt8[0xe9]), m("z"), 1),                                    # 0xE9 as an unsigned char: above 'z'
        (mb(UInt8[0x61, 0x00, 0x62]), m("a"), 0),                         # strcmp stops at the NUL: "a\0b" == "a"
        (mb(UInt8[0x61, 0x00, 0x62]), m("a\0c"), 0)
    ]
    for (m1, m2, want) in rows
        @test sign(LK.compareMatch(m1, m2)) == want
    end
    # stringMatch is the atom's name: the text and its padding NUL
    x = m("abc")
    @test LK.stringMatch(x)[1:3] == _s7_bytes("abc") && LK.stringMatch(x)[end] == 0x00
    @test x.length == 3
    # sorted by compareMatch, the matches are in the text order of strcmp
    texts = ["pear", "apple", "Zed", "apricot", "app", "b"]
    ms = [m(s) for s in texts]
    sorted = sort(ms; lt=(p, q) -> LK.compareMatch(p, q) < 0)
    @test [String(LK.stringMatch(p)[1:p.length]) for p in sorted] == sort(texts)
end

@testset "tracking: the atom a tracked text names" begin
    atoms = _s7_table()
    a = LK.atomValue(atoms, LK.lookupAtom(atoms, _s7_bytes("foo")))
    @test LK.tracking(a, _s7_bytes("foo"))
    @test !LK.tracking(a, _s7_bytes("fo"))
    @test !LK.tracking(a, _s7_bytes("fool"))
    @test !LK.tracking(a, _s7_bytes("Foo"))
    @test !LK.tracking(a, UInt8[])
    @test LK.tracking(LK.atomValue(atoms, LK.lookupAtom(atoms, UInt8[])), UInt8[])   # the empty atom, the empty text
    # a non-text blob type is never tracked, whatever its name: `[]` (a reserved symbol) against the text atom '[]'
    nil = LK.atomValue(atoms, LK.builtin_atom("nil"))
    @test nil.type === LK.reserved_symbol && nil.name[1:2] == _s7_bytes("[]")
    @test !LK.tracking(nil, _s7_bytes("[]"))
    quoted = LK.atomValue(atoms, LK.lookupAtom(atoms, _s7_bytes("[]")))
    @test quoted.type === LK.text_atom && LK.tracking(quoted, _s7_bytes("[]"))
end

@testset "is_identifier_text: the text of an unquoted atom" begin
    latin1(b::Vector{UInt8}) = LK.PL_chars_t(b, length(b), LK.ENC_ISO_LATIN_1, true)
    wide(s::String) = LK.PL_chars_t(
        collect(reinterpret(UInt8, UInt32[UInt32(c) for c in s])), length(s), LK.ENC_WCHAR, true
    )
    # (text, wanted): an atom start (a lower case letter), then letters, digits and `_`
    rows = Tuple{String, Bool}[
        ("abc", true), ("a1_", true), ("a", true), ("aB", true), ("a_", true), ("Abc", false),
        ("_x", false), ("", false), ("a b", false), ("a.b", false), ("1a", false), ("a-b", false)
    ]
    for (s, want) in rows
        @test LK.is_identifier_text(latin1(_s7_bytes(s))) == want
        @test LK.is_identifier_text(wide(s)) == want
    end
    # beyond ASCII: Latin-1 0xE9 (a lower case letter) starts and continues, 0xDC (upper case) does not start
    @test LK.is_identifier_text(latin1(UInt8[0xe9]))
    @test LK.is_identifier_text(wide("é"))
    @test LK.is_identifier_text(latin1(UInt8[0x61, 0xe9]))
    @test !LK.is_identifier_text(latin1(UInt8[0xdc, 0x6e, 0xef]))        # "Ünï"
    @test !LK.is_identifier_text(wide("Ünï"))
    @test LK.is_identifier_text(wide("日本"))                             # wide only: no Latin-1 text has these
    # the `default:` case, `assert(0)` upstream: a text that is neither Latin-1 nor wide is false here
    @test !LK.is_identifier_text(LK.PL_chars_t(_s7_bytes("abc"), 3, LK.ENC_UTF8, false))
end
