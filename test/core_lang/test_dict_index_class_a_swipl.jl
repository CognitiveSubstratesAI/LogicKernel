# ORIGINAL: SURGE-S19's gate — the class-A functions of pl-dict.c (src/pl-dict.jl: PL_for_dict with dict_helper and public_for_dict_helper, PL_get_dict_key, kv_code and cmp_kv_pos) and of pl-index.c (src/pl-index.jl: index_of_word, deleteClauseList!); upstream has no such test.
# test/core_lang/test_dict_index_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. Where swipl can be asked, the value is its answer; the rest is written from the C at the pin
# (`git show 18168e629eab:src/pl-dict.c`, `…/pl-index.c`):
#   * PL_for_dict with PL_FOR_DICT_SORTED visits the pairs in the standard order of terms of the keys: the order
#     `dict_pairs/3` returns them in (pl-dict.c puts them with `_PL_for_dict(dict, put_pair, &ctx, PL_FOR_DICT_SORTED)`),
#     so the expected key order is the list swipl's `dict_pairs(_{b:1, 2:x, a:3, 1:y}, _, P)` gives: [1, 2, a, b]
#     (numbers before atoms). Without the flag upstream's order is not defined, so the rows compare the SET of pairs.
#   * PL_get_dict_key is the lookup `get_dict/3` does with a bound key: the value is the one the pair was made with.
# Hand-written, because no Prolog goal reaches the function (a C-interface helper or a data-structure function):
# cmp_kv_pos (pl-dict.c:1138-1144), index_of_word (pl-index.c:254-257: the key `indexOfWord` gives, which is 0 for a
# variable, the atom for an atom, the functor for a compound), deleteClauseList (pl-index.c:1167-1190).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-dict.jl, src/pl-index.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(db, t)` — the value `i` is term reference `t + i - 1`."
function _s19_engine(vs::Vector{_R})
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

"The list of the pairs `ps` (`key => value`) as a term."
_s19_pairs(ps) = _rlist((_rf("-", k, v) for (k, v) in ps)...)

"The dict made of the pairs `ps`, in a new engine: `(ld, dict)`."
function _s19_dict(ps)
    db, t = _s19_engine(_R[_s19_pairs(ps)])
    ld = db.ld
    tag = LK.PL_new_term_ref(ld)
    dict = LK.PL_new_term_ref(ld)
    @test LK.PL_get_dict_ex(ld, t, tag, dict, LK.DICT_GET_PAIRS)
    @test LK.PL_is_dict(ld, dict)
    return ld, dict
end

"A dict key as a plain value: the atom's name, or the integer."
_s19_key(x::_R) = kind(x) === SYM ? lk_name(x) : lk_value(x)

# The `PL_for_dict` callback's closure: `seen` takes `(key, value, ld)` of each call; the call number `stop_at` (0: never)
# returns 7, as a callback that wants the walk to end returns a non-zero value.
struct _S19Collect
    seen::Vector{Any}
    stop_at::Int
end
function _s19_cb(ld, key::Int, value::Int, c::_S19Collect)::Int
    push!(c.seen, (_s19_key(lk_answer(ld, key)), lk_answer(ld, value), ld))
    return length(c.seen) == c.stop_at ? 7 : 0
end

@testset "PL_get_dict_key: the value of a key, false for no such key or no dict" begin
    ld, dict = _s19_dict(
        [
        _rs("a") => _rg(Int64(1)), _rs("b") => _rg(Int64(2)),
        _rs("c") => _rf("f", _rs("x")), _rs("d") => _rv(1)
    ]
    )
    atom(name) = LK._atom_word!(ld, _rs(name))

    for (name, want) in (("a", Int64(1)), ("b", Int64(2)))
        v = LK.PL_new_term_ref(ld)
        @test LK.PL_get_dict_key(ld, atom(name), dict, v)
        @test lk_value(lk_answer(ld, v)) == want
    end

    # a compound value
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_get_dict_key(ld, atom("c"), dict, v)
    r = lk_answer(ld, v)
    @test lk_name(child(r, 1)) == :f && nchildren(r) == 2 && lk_name(child(r, 2)) == :x

    # an unbound value: the term reference now holds the variable of the dict's cell
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_get_dict_key(ld, atom("d"), dict, v)
    @test kind(lk_answer(ld, v)) === VAR

    # no such key: false, no exception, the reference is left as it was (unbound)
    v = LK.PL_new_term_ref(ld)
    @test !LK.PL_get_dict_key(ld, atom("z"), dict, v)
    @test ld.exception_term == 0
    @test kind(lk_answer(ld, v)) === VAR

    # no dict: false and no exception (get_dict_ex(…, false)); a list of pairs is no dict either
    db2, t2 = _s19_engine(_R[_rs("foo"), _s19_pairs([_rs("a") => _rg(Int64(1))])])
    for i in 0:1
        v = LK.PL_new_term_ref(db2.ld)
        @test !LK.PL_get_dict_key(db2.ld, LK._atom_word!(db2.ld, _rs("a")), t2 + i, v)
        @test db2.ld.exception_term == 0
    end

    # a dict without pairs has no key
    ld0, dict0 = _s19_dict(Pair{_R, _R}[])
    v = LK.PL_new_term_ref(ld0)
    @test !LK.PL_get_dict_key(ld0, LK._atom_word!(ld0, _rs("a")), dict0, v)
end

@testset "PL_for_dict: every pair, in standard order with PL_FOR_DICT_SORTED, stopping on non-zero" begin
    ps = [
        _rs("b") => _rg(Int64(1)), _rg(Int64(2)) => _rs("x"), _rs("a") => _rg(Int64(3)),
        _rg(Int64(1)) => _rs("y")
    ]
    ld, dict = _s19_dict(ps)

    # sorted: swipl's dict_pairs(_{b:1, 2:x, a:3, 1:y}, _, P) is [1-y, 2-x, a-3, b-1]
    c = _S19Collect(Any[], 0)
    @test LK.PL_for_dict(ld, dict, _s19_cb, c, LK.PL_FOR_DICT_SORTED) == 0
    @test [s[1] for s in c.seen] == Any[1, 2, :a, :b]
    @test lk_name(c.seen[1][2]) == :y && lk_name(c.seen[2][2]) == :x
    @test lk_value(c.seen[3][2]) == 3 && lk_value(c.seen[4][2]) == 1

    # the callback is given the local data it was called with
    @test all(s -> s[3] === ld, c.seen)

    # unsorted: the same four pairs, in the kernel's order (upstream: not defined)
    c = _S19Collect(Any[], 0)
    @test LK.PL_for_dict(ld, dict, _s19_cb, c, 0) == 0
    @test length(c.seen) == 4
    @test Set(s[1] for s in c.seen) == Set(Any[1, 2, :a, :b])

    # a callback that returns non-zero ends the walk and its value is the result (pl-dict.c: "Returns immediately")
    c = _S19Collect(Any[], 2)
    @test LK.PL_for_dict(ld, dict, _s19_cb, c, LK.PL_FOR_DICT_SORTED) == 7
    @test [s[1] for s in c.seen] == Any[1, 2]

    # a dict without pairs: the callback is not called, the result is 0
    ld0, dict0 = _s19_dict(Pair{_R, _R}[])
    c = _S19Collect(Any[], 0)
    @test LK.PL_for_dict(ld0, dict0, _s19_cb, c, LK.PL_FOR_DICT_SORTED) == 0
    @test isempty(c.seen)

    # the public form is `pl_for_dict` with `dict_helper`'s callback: the same pairs, `last` dropped
    h = LK.dict_helper(ld, _s19_cb, _S19Collect(Any[], 0))
    av = LK.PL_new_term_refs(ld, 2)
    LK.pl_dict_pair(ld, dict, nothing, 0, av)
    @test LK.public_for_dict_helper(av, av + 1, h, true) == 0
    @test length(h.closure.seen) == 1
end

@testset "cmp_kv_pos: the order of the pairs' code by key word" begin
    k(key, start=0, len=1) = LK.kv_code(UInt64(key), start, len)
    @test LK.cmp_kv_pos(k(1), k(2)) == -1
    @test LK.cmp_kv_pos(k(2), k(1)) == 1
    @test LK.cmp_kv_pos(k(5), k(5)) == 0
    # only the key is compared, not where the code starts or how long it is
    @test LK.cmp_kv_pos(k(5, 0, 1), k(5, 9, 4)) == 0
    # the key is a `word`: unsigned
    @test LK.cmp_kv_pos(k(typemax(UInt64)), k(1)) == 1
    @test LK.cmp_kv_pos(k(0), k(typemax(UInt64))) == -1

    # qsort(kv_pos, fields, sizeof(*kv_pos), cmp_kv_pos): key ascending, the start and length stay with their key
    v = [k(30, 0, 2), k(10, 2, 3), k(20, 5, 1)]
    sort!(v; lt=(a, b) -> LK.cmp_kv_pos(a, b) < 0)
    @test [x.key for x in v] == UInt64[10, 20, 30]
    @test [(x.start, x.len) for x in v] == [(2, 3), (5, 1), (0, 2)]
end

@testset "index_of_word: the key of a term: 0 for a variable, the atom, the functor" begin
    db, t = _s19_engine(
        _R[
            _rs("a"), _rs("b"), _rf("f", _rs("x"), _rs("y")), _rf("f", _rs("p"), _rs("q")),
            _rf("g", _rs("x"), _rs("y")), _rg(Int64(1)), _rg(Int64(1)), _rg(Int64(2)),
            _rg("str"), _rg("str"), _rg("other"), _rg(1.5), _rg(1.5)
        ]
    )
    ld = db.ld
    key(i) = LK.index_of_word(ld, -(t + i + 1))     # the term reference `t + i`
    atom(name) = LK._atom_word!(ld, _rs(name))

    # an atom: the atom itself (`case TAG_ATOM: break;`, then `return w`)
    @test key(0) == atom("a") && key(1) == atom("b") && key(0) != key(1)

    # a compound: its functor, whatever its arguments (`case TAG_COMPOUND: w = *valPtr(w)`)
    @test key(2) == key(3)
    @test key(2) == LK.lookupFunctorDef(ld.functors, atom("f"), 2)
    @test key(2) != key(4)
    @test key(4) == LK.lookupFunctorDef(ld.functors, atom("g"), 2)

    # a number or a string: equal values give equal keys. A term type that gives its values no `gnd_key` keys them 0, a
    # wildcard (src/pl-index.jl `_value_index_key`), so "different values, different keys" holds where the key is not 0.
    @test key(5) == key(6) && key(8) == key(9) && key(11) == key(12)
    @test key(5) == 0 || (key(5) != key(7) && key(5) != key(8))
    @test key(8) == 0 || key(8) != key(10)

    # a variable: 0 (not indexable; `case TAG_VAR: return 0`)
    v = LK.PL_new_term_ref(ld)
    @test LK.index_of_word(ld, -(v + 1)) == 0

    # a reference is followed (`case TAG_REFERENCE: w = *unRef(w); continue`): a variable bound to an atom, to a
    # compound, and a variable bound to a variable
    r1 = LK.PL_new_term_ref(ld)
    @test LK.PL_unify(ld, r1, t)
    @test LK.index_of_word(ld, -(r1 + 1)) == atom("a")
    r2 = LK.PL_new_term_ref(ld)
    @test LK.PL_unify(ld, r2, t + 2)
    @test LK.index_of_word(ld, -(r2 + 1)) == key(2)
    r3 = LK.PL_new_term_ref(ld)
    w3 = LK.PL_new_term_ref(ld)
    @test LK.PL_unify(ld, r3, w3)
    @test LK.index_of_word(ld, -(r3 + 1)) == 0

    # it is the key a clause search uses for the same argument
    @test key(0) == LK._argv_key(LK.argv_frame(ld, t), 0)
    @test key(2) == LK._argv_key(LK.argv_frame(ld, t), 2)
end

@testset "deleteClauseList!: the clause's reference is unlinked, the count and the ends follow" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    cls = [_radd!(db, _rf("p", _rg(Int64(i)))) for i in 1:4]

    # A clause list holding `cls[idx]` in that order.
    function make(idx)
        cl = LK.ClauseList{_R}()
        prev = nothing
        for i in idx
            cr = LK.newClauseRef(cls[i], UInt64(0))
            if prev === nothing
                cl.first_clause = cr
            else
                prev.next = cr
            end
            cl.last_clause = cr
            prev = cr
        end
        cl.number_of_clauses = UInt32(length(idx))
        return cl
    end
    # The clauses of `cl`, in order, as indexes into `cls`.
    function order(cl)
        out = Int[]
        cr = cl.first_clause
        while cr !== nothing
            push!(out, findfirst(c -> c === cr.clause, cls))
            cr = cr.next
        end
        return out
    end

    # the middle: the neighbours are linked, neither end moves (pl-index.c: `prev->next = cr->next`)
    cl = make(1:4)
    @test LK.deleteClauseList!(cl, cls[2]) === nothing
    @test order(cl) == [1, 3, 4] && cl.number_of_clauses == 3
    @test cl.first_clause.clause === cls[1] && cl.last_clause.clause === cls[4]

    # the first: the list starts at the next one (`cl->first_clause = cr->next`)
    cl = make(1:4)
    LK.deleteClauseList!(cl, cls[1])
    @test order(cl) == [2, 3, 4] && cl.number_of_clauses == 3
    @test cl.first_clause.clause === cls[2] && cl.last_clause.clause === cls[4]

    # the last: the list ends at the one before (`cl->last_clause = prev`)
    cl = make(1:4)
    LK.deleteClauseList!(cl, cls[4])
    @test order(cl) == [1, 2, 3] && cl.number_of_clauses == 3
    @test cl.last_clause.clause === cls[3] && cl.last_clause.next === nothing

    # the only one: the list is empty, both ends are nothing
    cl = make(2:2)
    LK.deleteClauseList!(cl, cls[2])
    @test cl.first_clause === nothing && cl.last_clause === nothing &&
        cl.number_of_clauses == 0

    # all of them, one after the other, from the front
    cl = make(1:4)
    for i in 1:4
        LK.deleteClauseList!(cl, cls[i])
        @test cl.number_of_clauses == 4 - i
    end
    @test cl.first_clause === nothing && cl.last_clause === nothing

    # a clause that is not in the list (pl-index.c:1188 `assert(0)`, ported as `@assert false`): an error, and the list is as it was
    cl = make(1:3)
    @test_throws AssertionError LK.deleteClauseList!(cl, cls[4])
    @test order(cl) == [1, 2, 3] && cl.number_of_clauses == 3

    # the erased-clause count is not touched
    cl = make(1:3)
    cl.erased_clauses = 2
    LK.deleteClauseList!(cl, cls[2])
    @test cl.erased_clauses == 2
end
