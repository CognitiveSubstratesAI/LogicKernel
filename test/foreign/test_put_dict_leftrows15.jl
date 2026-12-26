# ORIGINAL: white-box rows of the pl-fli.c functions LEFTROWS15 ported (PL_put_bool, PL_put_dict) on a booted database — no swipl-devel
# counterpart in tests/: swipl cannot be asked for a C call. The rows read the term the call made through the term-reference API
# (PL_is_dict, PL_get_name_arity, _PL_get_arg, PL_get_atom, PL_get_integer).
# test/foreign/test_put_dict_leftrows15.jl — the expected values are written from src/pl-fli.c at the pin 18168e62 (PL_put_bool: the atom
# true or false, pl-fli.c:3082; PL_put_dict: pl-fli.c:4519-4562): the layout dict(Tag, Value1, Key1, ...), the pairs ordered by the KEY
# WORD (dict_order: an atom's word grows with the order the atoms were created, so the rows make their atoms in a known order), a
# duplicate key refused with error(duplicate_key(Key), _).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS15.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — a dict is words on the global stack built from term-layer atoms: src/pl-dict.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_lp_sym(n) = lk_sym(_LP, Symbol(n))
_lp_gnd(v) = lk_gnd(_LP, v)

"A fresh booted database with its foreign frame open: `(gd, ld)`."
function _lp_engine()
    gd = LK.PL_global_data{_LP}()
    ld = LK.PL_local_data{_LP}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The atoms `names` made in this order: their words grow in this order (a fresh atom table index each)."
function _lp_atoms!(ld, names)
    for n in names
        LK._atom_word!(ld, _lp_sym(n))
    end
    return [_lp_sym(n) for n in names]
end

"`n` consecutive term references holding the integers `vals`."
function _lp_ints(ld, vals)
    r = LK.PL_new_term_refs(ld, length(vals))
    for (i, v) in enumerate(vals)
        @test LK.PL_put_integer(ld, r + i - 1, v)
    end
    return r
end

"What a term reference holds, for the rows: `:var`, an integer, an atom's name, or `:other`."
function _lp_val(ld, a)
    LK.PL_is_variable(ld, a) && return :var
    n = LK.PL_get_integer(ld, a)
    n === nothing || return n
    at = LK.PL_get_atom(ld, a)
    at === nothing || return String(lk_name(at))
    return :other
end

"Argument `i` of the compound `t` in a new term reference."
function _lp_arg(ld, t, i)
    a = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_get_arg(ld, i, t, a)
    return a
end

"The dict `t` holds as `(tag, [(key, value), ...])` in the stored order; the tag is `:var` for an unbound one."
function _lp_dict(ld, t)
    @test LK.PL_is_dict(ld, t)
    na = LK.PL_get_name_arity(ld, t)
    @test na !== nothing
    n = (na[2] - 1) ÷ 2                                     # dict/(2*pairs+1)
    tag = _lp_val(ld, _lp_arg(ld, t, 1))
    pairs = [
        (_lp_val(ld, _lp_arg(ld, t, 3 + 2 * j)), _lp_val(ld, _lp_arg(ld, t, 2 + 2 * j))) for
        j in 0:(n - 1)
    ]
    return tag, pairs
end

"The pending exception's formal as `(name, first argument's atom name)`; the exception is cleared."
function _lp_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    LK.PL_clear_exception(ld)
    return String(lk_name(na[1])), a1
end

@testset "PL_put_bool" begin
    # pl-fli.c:3082-3088: PL_put_atom(t, val ? ATOM_true : ATOM_false); true
    gd, ld = _lp_engine()
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_bool(ld, t, true)
    @test _lp_val(ld, t) == "true"
    @test LK.PL_put_bool(ld, t, false)                      # overwrites what t held
    @test _lp_val(ld, t) == "false"
    @test LK.PL_put_integer(ld, t, 7)
    @test LK.PL_put_bool(ld, t, true)                       # also over an integer
    @test _lp_val(ld, t) == "true"
    @test lk_eq(LK.PL_get_atom(ld, t), _lp_sym("true"))          # the atom `true`, the one PL_unify_bool binds
    # the two results are not the same atom
    u = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_bool(ld, u, false)
    @test !lk_eq(LK.PL_get_atom(ld, u), LK.PL_get_atom(ld, t))
end

@testset "PL_put_dict: tag, pairs, ordered by the key word" begin
    gd, ld = _lp_engine()
    # make `lr15_kz` before `lr15_ka` before `lr15_km`: the words (and so the order dict_order stores) are kz < ka < km, not alphabetical
    kz, ka, km = _lp_atoms!(ld, ["lr15_kz", "lr15_ka", "lr15_km"])
    tag = _lp_atoms!(ld, ["lr15_point"])[1]
    vals = _lp_ints(ld, [10, 20, 30])                       # values+i belongs to keys[i+1]
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t, tag, 3, _LP[km, kz, ka], vals)      # given as km=10, kz=20, ka=30
    tg, pairs = _lp_dict(ld, t)
    @test tg == "lr15_point"
    @test pairs == [("lr15_kz", 20), ("lr15_ka", 30), ("lr15_km", 10)]   # sorted by key word, each value kept with its key
    # the value references are left as they were
    @test _lp_val(ld, vals) == 10 && _lp_val(ld, vals + 2) == 30
    # one pair
    t1 = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t1, tag, 1, _LP[ka], vals + 1)
    @test _lp_dict(ld, t1) == ("lr15_point", [("lr15_ka", 20)])
end

@testset "PL_put_dict: no tag, no pairs" begin
    gd, ld = _lp_engine()
    ka = _lp_atoms!(ld, ["lr15_ka"])[1]
    vals = _lp_ints(ld, [1])
    # tag 0 (nothing): the tag cell is an unbound variable (setVar)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t, nothing, 1, _LP[ka], vals)
    @test _lp_dict(ld, t) == (:var, [("lr15_ka", 1)])
    # len 0: size 2 cells, `_{}`; dict/1
    t0 = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t0, nothing, 0, _LP[], vals)
    @test _lp_dict(ld, t0) == (:var, Tuple{Any, Any}[])
    na = LK.PL_get_name_arity(ld, t0)
    @test na[2] == 1
end

@testset "PL_put_dict: integer keys" begin
    # a key may be a tagged integer (isTaggedInt(keys[i])): its word grows with the integer, so 1 < 2 < 5
    gd, ld = _lp_engine()
    vals = _lp_ints(ld, [50, 20, 10])
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t, nothing, 3, _LP[_lp_gnd(5), _lp_gnd(2), _lp_gnd(1)], vals)
    @test _lp_dict(ld, t) == (:var, [(1, 10), (2, 20), (5, 50)])
end

@testset "PL_put_dict: a value is linked, an unbound one shared" begin
    # *p++ = linkValI(valTermRef(values)): the cell holds what the reference dereferences to; an unbound variable by reference
    gd, ld = _lp_engine()
    ka, kb = _lp_atoms!(ld, ["lr15_ka", "lr15_kb"])
    vals = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_variable(ld, vals)
    @test LK.PL_put_atom(ld, vals + 1, _lp_sym("lr15_av"))
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_dict(ld, t, nothing, 2, _LP[ka, kb], vals)
    @test _lp_dict(ld, t) == (:var, [("lr15_ka", :var), ("lr15_kb", "lr15_av")])
    @test LK.PL_unify_integer(ld, vals, 99)                 # binding the variable shows in the dict
    @test _lp_dict(ld, t) == (:var, [("lr15_ka", 99), ("lr15_kb", "lr15_av")])
end

@testset "PL_put_dict: a duplicate key" begin
    # dict_order finds the duplicate; gTop -= size; error(duplicate_key(Key), _) and false; t is left alone
    gd, ld = _lp_engine()
    ka, kb = _lp_atoms!(ld, ["lr15_ka", "lr15_kb"])
    vals = _lp_ints(ld, [1, 2, 3])
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    @test !LK.PL_put_dict(ld, t, nothing, 3, _LP[ka, kb, ka], vals)
    @test _lp_formal(ld) == ("duplicate_key", "lr15_ka")
    @test LK.PL_is_variable(ld, t)                          # nothing was put
    # a duplicate integer key
    @test !LK.PL_put_dict(ld, t, nothing, 2, _LP[_lp_gnd(3), _lp_gnd(3)], vals)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    LK.PL_clear_exception(ld)
    # after the refusals the stack still takes a good dict
    @test LK.PL_put_dict(ld, t, nothing, 2, _LP[ka, kb], vals)
    @test _lp_dict(ld, t) == (:var, [("lr15_ka", 1), ("lr15_kb", 2)])
end
