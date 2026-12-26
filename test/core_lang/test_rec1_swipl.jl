# ORIGINAL: REC1's rows — pl-rec.c `unallocRecordList`, `free_recordlist_symbol`, `unallocRecordRef`, `scanAtomsRecord` (with its
# `skipSizeInt`, `skipLong`) of swipl-devel 18168e629eab. The first three are C memory devices, so their rows are WHITE-BOX on the
# state they leave; `scanAtomsRecord` walks a record's code, tested on hand-made code (every opcode, in the order of the C's `work`
# counter) and on records compiled from terms. The recorded database behaviour around them (what the new call in `release_record`
# must not change) takes its answers from swipl 10.1.20 (`swipl -g ... -t halt`, 2026-12-11):
#   recordz(k, f(a,[b,c],X,1,Y,X,[],g(Z,Z)), R), recorded(k, T, R)   T = f(a,[b,c],A,1,B,A,[],g(C,C))
#   erase(R)                                                          true; then recorded(k, _, R) fails, instance(R, _) fails
#   recorda(k, f(A,B,A)), recordz(k, g(1.5,"s",100000000000000000000)), recorded(k, T)   T = f(A,B,A) first, then g(1.5,"s",1000...)
#   all erased: current_key(K)                                        fails
# test/core_lang/test_rec1_swipl.jl — on every term type:
#   * unallocRecordList: every reference of the list: record dropped, R_NOLOCK set, R_DBREF and R_ERASED kept, the links not
#     touched; an empty list; the same through free_recordlist_symbol (the key word is not used);
#   * unallocRecordRef: returns nothing, changes nothing; release_record's two branches (a live record: R_DBREF cleared, an erased
#     one: the reference stays as it is, true);
#   * scanAtomsRecord: hand-made code of every opcode (atoms in the order of the code, `[]` as ld.atom_nil_w, the multi-byte
#     sizes and integers skipped, ALLOCVAR/ATTVAR/CONS/COMPOUND work counts, trailing junk, an unknown opcode), records compiled
#     from terms (nested, no atoms, big numbers, a cyclic term);
#   * the recorded database rows above, through recordz/3, recorded/3, erase/1, instance/2, current_key/1.
# NOT TESTED HERE (left for a later piece): `PL_record_external`, `PL_erase_external`, `addFloat`, `addUnalignedBuf` (no external
# records), `freeRecord` (the kernel's record has no `flags`/`references` for R_DUPLICATE), `markAtomsRecord` (no atom GC).
# Mutation-tested by tools/mutants/REC1.py.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_res(x) = lk_sym(_RE, Symbol(x))
_ref(name, args...) = mk_expr(_RE, _RE[_res(name), args...])
_rev() = mk_var(_RE, LK.fresh_var_keys!(1))
_rel(xs...) = foldr((x, t) -> _ref("[|]", x, t), xs; init=mk_nil(_RE))

"A put of `v` into a new term reference."
function _re_put(ld, v::_RE, pvm=LK.PutVarMap())::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, v, pvm)
    return t
end

"The word of the atom `name` (the key word of the atom)."
_re_aw(ld, name) = LK.getKeyEx(ld, _re_put(ld, _res(name)))

"A fresh database and local data."
function _re_db()
    gd = LK.PL_global_data{_RE}()
    return gd, LK.PL_local_data{_RE}(gd)
end

"An integer for `_re_code`: its byte count and bytes (`addInt64`), not a size."
_re_i(v) = (:i, Int64(v))

"A record made of the opcodes `ops` (each `(opcode, args...)` with an `Int` size, a `_re_i` integer or a word)."
function _re_code(ops...; tail::Vector{UInt8}=UInt8[])
    info = LK.compile_info{_RE}(UInt8[], Int[], _RE[], Tuple{Int, LK.word}[], 0, 0)
    for op in ops
        LK.addOpCode(info, op[1])
        for a in op[2:end]
            if a isa Tuple                                  # `_re_i(v)`: a signed integer (Int is Int64 here)
                LK.addInt64(info, a[2])
            elseif a isa Int
                LK.addSizeInt(info, a)
            else
                LK.addWord(info, a)
            end
        end
    end
    append!(info.code, tail)
    return LK.record{_RE}(0, 0, UInt32(0), info.code, _RE[])
end

"The atoms `scanAtomsRecord` finds, in order."
function _re_scan(ld, r)
    got = LK.word[]
    LK.scanAtomsRecord(ld, r, a -> push!(got, a))
    return got
end

"A term as its shape: variables `V<i>` by first occurrence, atoms and functors by their text."
function _re_enc(t::_RE, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "[]" : String(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        return v isa AbstractString ? "\"$v\"" : string(v)
    end
    return String(sym_text(child(t, 1))) * "(" *
           join([_re_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

"Call the system predicate `name` on `args` once: `(:true | :false | :exception, answers)`."
function _re_kcall(gd::LK.PL_global_data{T}, ld, name::String, args::Vector{T}) where {T}
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(T, Symbol(name))), length(args), LK.MODULE_system(gd)
    )
    @assert proc !== nothing "no system predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    status = :false
    ans = T[]
    rc = LK.PL_next_solution(gd, ld, qid)
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        status = :true
        ans = lk_answers(ld, [a + i - 1 for i in 1:length(args)]...)
    elseif rc == LK.PL_S_EXCEPTION
        status = :exception
        ans = T[lk_answer(ld, LK.PL_exception(ld, qid))]
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return status, ans
end

"A key's list with `n` records (`recordz`, each `f(i)`), as `(gd, ld, list, refs)`."
function _re_list(n::Int)
    gd, ld = _re_db()
    kw = _re_aw(ld, "k")
    for i in 1:n
        @assert LK.PL_record_az(
            ld, kw, _re_put(ld, _ref("f", lk_gnd(_RE, i))), 0, LK.RECORDZ
        )
    end
    l = LK.lookupRecordList(gd, kw)
    refs = LK.RecordRef{_RE}[]
    r = l.firstRecord
    while r !== nothing
        push!(refs, r)
        r = r.next
    end
    return gd, ld, l, refs, kw
end

@testset "REC1 unallocRecordList: every reference freed, R_NOLOCK set, the rest of the flags and the links kept" begin
    gd, ld, l, refs, kw = _re_list(3)
    # the premises: three linked references with a record each, no flag the function sets
    @test length(refs) == 3 && all(r -> r.record !== nothing, refs)
    @test all(r -> (r.flags & LK.R_NOLOCK) == 0, refs)
    LK.acquire_record(refs[2])                              # R_DBREF on the middle one
    refs[3].flags |= LK.R_ERASED
    before = [r.flags for r in refs]
    @test (before[2] & LK.R_DBREF) != 0 && (before[3] & LK.R_ERASED) != 0
    @test LK.R_NOLOCK == 0x08 && (LK.R_NOLOCK & (LK.R_ERASED | LK.R_DBREF)) == 0
    @test LK.unallocRecordList(gd, l) === nothing
    for (i, r) in enumerate(refs)
        @test r.record === nothing                          # freeRecordRef(r)
        @test r.flags == before[i] | LK.R_NOLOCK            # set(r->record, R_NOLOCK): the other flags stay
    end
    # the links are not touched (upstream frees the memory, there is no unlinking); the list itself is unchanged
    @test l.firstRecord === refs[1] && refs[1].next === refs[2] && refs[2].next === refs[3]
    @test refs[3].next === nothing && l.lastRecord === refs[3] && refs[2].prev === refs[1]
    # a list freed twice, and an empty list, are fine
    @test LK.unallocRecordList(gd, l) === nothing
    @test all(r -> r.record === nothing && (r.flags & LK.R_NOLOCK) != 0, refs)
    empty = LK.lookupRecordList(gd, _re_aw(ld, "other"))
    @test empty.firstRecord === nothing
    @test LK.unallocRecordList(gd, empty) === nothing
end

@testset "REC1 free_recordlist_symbol: the table's free_symbol, the list freed, the key unused" begin
    gd, ld, l, refs, kw = _re_list(2)
    @test all(r -> r.record !== nothing, refs)
    @test LK.free_recordlist_symbol(gd, kw, l) === nothing
    @test all(r -> r.record === nothing && (r.flags & LK.R_NOLOCK) == LK.R_NOLOCK, refs)
    # the key word is not read: any word frees the list's references all the same
    gd2, ld2, l2, refs2, kw2 = _re_list(2)
    @test LK.free_recordlist_symbol(gd, LK.word(0), l2) === nothing
    @test all(r -> r.record === nothing && (r.flags & LK.R_NOLOCK) != 0, refs2)
    # no other list is touched
    gd3, ld3 = _re_db()
    kz = _re_aw(ld3, "z")
    ky = _re_aw(ld3, "y")
    for kw3 in (kz, ky)
        @test LK.PL_record_az(ld3, kw3, _re_put(ld3, _res("a")), 0, LK.RECORDZ)
    end
    lz, ly = LK.lookupRecordList(gd3, kz), LK.lookupRecordList(gd3, ky)
    @test LK.free_recordlist_symbol(gd, kz, lz) === nothing
    @test lz.firstRecord.record === nothing
    @test ly.firstRecord.record !== nothing && (ly.firstRecord.flags & LK.R_NOLOCK) == 0
end

@testset "REC1 unallocRecordRef: nothing freed, nothing changed; release_record's two branches" begin
    gd, ld, l, refs, kw = _re_list(2)
    r1, r2 = refs
    LK.acquire_record(r1)
    f1, rec1 = r1.flags, r1.record
    @test (f1 & LK.R_DBREF) != 0 && rec1 !== nothing
    @test LK.unallocRecordRef(r1) === nothing
    @test r1.flags == f1 && r1.record === rec1 && r1.serial == 0 && r1.list === l
    @test l.firstRecord === r1 && r1.next === r2
    # release_record of a live record: R_DBREF cleared, the record kept, true
    @test LK.release_record(r1) === true
    @test (r1.flags & LK.R_DBREF) == 0 && r1.record === rec1
    # of an erased one (record === nothing): the reference is as it was, true (the else branch: unallocRecordRef)
    LK.acquire_record(r2)
    LK.freeRecordRef(gd, r2)
    f2 = r2.flags
    @test r2.record === nothing && (f2 & LK.R_DBREF) != 0
    @test LK.release_record(r2) === true
    @test r2.flags == f2 && r2.record === nothing           # R_DBREF stays: only the live branch clears it
end

@testset "REC1 scanAtomsRecord: hand-made code, the atoms in the order of the code" begin
    gd, ld = _re_db()
    a, b, c = _re_aw(ld, "a"), _re_aw(ld, "b"), _re_aw(ld, "c")
    nil = ld.atom_nil_w
    f3 = LK.getKeyEx(ld, _re_put(ld, _ref("f", _res("x"), _res("y"), _res("z"))))
    f1 = LK.getKeyEx(ld, _re_put(ld, _ref("h", _res("x"))))
    @test length(unique([a, b, c, nil])) == 4 && LK.arityFunctor(ld.functors, f3) == 3
    @test LK.arityFunctor(ld.functors, f1) == 1
    OP = (; V=LK.PL_TYPE_VARIABLE, A=LK.PL_TYPE_ATOM, N=LK.PL_TYPE_NIL,
        T=LK.PL_TYPE_TAGGED_INTEGER,
        C=LK.PL_TYPE_COMPOUND, L=LK.PL_TYPE_CONS, Y=LK.PL_REC_CYCLE, X=LK.PL_REC_ALLOCVAR,
        AV=LK.PL_TYPE_ATTVAR, VAL=LK.PL_REC_VALUE)
    # a single cell
    @test _re_scan(ld, _re_code((OP.A, a))) == [a]
    @test _re_scan(ld, _re_code((OP.N,))) == [nil]
    @test _re_scan(ld, _re_code((OP.V, 0))) == LK.word[]
    @test _re_scan(ld, _re_code((OP.T, _re_i(7)))) == LK.word[]
    @test _re_scan(ld, _re_code((OP.VAL, 3))) == LK.word[]
    # a compound: its arguments, the functor's name is no atom
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.A, a), (OP.A, b), (OP.N,))) == [a, b, nil]
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.A, a), (OP.A, a), (OP.A, a))) == [a, a, a]
    @test _re_scan(ld, _re_code((OP.C, f1), (OP.A, c))) == [c]
    # nested: the work counts add up (f(g(a,b)...)): f/3 with a compound h/1 in the middle
    @test _re_scan(
        ld, _re_code((OP.C, f3), (OP.A, a), (OP.C, f1), (OP.A, b), (OP.A, c))
    ) == [a, b, c]
    # a list cell takes two
    @test _re_scan(ld, _re_code((OP.L,), (OP.A, a), (OP.L,), (OP.A, b), (OP.N,))) ==
        [a, b, nil]
    @test _re_scan(ld, _re_code((OP.L,), (OP.L,), (OP.A, a), (OP.A, b), (OP.N,))) ==
        [a, b, nil]
    # variables: the number is skipped, one byte or more (128 and 20000 take two and three bytes)
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.V, 5), (OP.A, a), (OP.V, 0))) == [a]
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.V, 128), (OP.A, a), (OP.V, 20000))) == [a]
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.V, 127), (OP.V, 129), (OP.A, b))) == [b]
    # tagged integers: the byte count then the bytes (1, 2 and 8 bytes)
    @test _re_scan(
        ld, _re_code((OP.C, f3), (OP.T, _re_i(1)), (OP.T, _re_i(-300)), (OP.A, a))
    ) == [a]
    @test _re_scan(
        ld,
        _re_code(
            (OP.C, f3),
            (OP.T, _re_i(typemin(Int64))),
            (OP.A, b),
            (OP.T, _re_i(typemax(Int64)))
        )
    ) == [b]
    # an indirect: its index is skipped (a multi-byte one too)
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.VAL, 1), (OP.A, a), (OP.VAL, 200))) == [a]
    # a cycle: its offset is skipped
    @test _re_scan(ld, _re_code((OP.C, f3), (OP.Y, 0), (OP.A, a), (OP.Y, 300))) == [a]
    # a root attributed variable: ALLOCVAR, then ATTVAR with its number and the attribute list (one term)
    @test _re_scan(ld, _re_code((OP.X,), (OP.AV, 0), (OP.L,), (OP.A, a), (OP.N,))) ==
        [a, nil]
    @test _re_scan(ld, _re_code((OP.X,), (OP.AV, 200), (OP.A, b))) == [b]
    # an attributed variable inside a compound: ATTVAR then its attributes (counts one more cell)
    @test _re_scan(
        ld, _re_code((OP.C, f1), (OP.AV, 1), (OP.A, c))
    ) == [c]
    @test _re_scan(
        ld, _re_code((OP.C, f3), (OP.AV, 1), (OP.A, c), (OP.A, a), (OP.A, b))
    ) == [c, a, b]
    # the scan ends where the term ends: a byte past it is the assertion's
    @test_throws AssertionError _re_scan(ld, _re_code((OP.A, a); tail=UInt8[0x01]))
    @test_throws AssertionError _re_scan(
        ld, _re_code((OP.C, f1), (OP.A, a); tail=UInt8[LK.PL_TYPE_ATOM])
    )
    # an opcode the kernel does not write
    @test_throws ErrorException _re_scan(ld, _re_code((0x7f,)))
    @test_throws ErrorException _re_scan(ld, _re_code((0x00,)))
end

"A record with the code `write(info)` writes with pl-rec.c's writers, in the external form."
function _re_written(::Type{T}, write) where {T}
    info = LK.compile_info{T}(UInt8[], Int[], T[], Tuple{Int, LK.word}[], 0, 0)
    info.external = true
    write(info)
    return LK.record{T}(0, 0, LK.R_NOLOCK, info.code, T[])
end

"A compound of functor `f`: the argument `write(info)` writes, then the atoms `a` and `b`."
function _re_after(::Type{T}, f::LK.word, a::LK.word, b::LK.word, write) where {T}
    return _re_written(T, info -> begin
        LK.addOpCode(info, LK.PL_TYPE_COMPOUND)
        LK.addWord(info, f)
        write(info)
        for x in (a, b)
            LK.addOpCode(info, LK.PL_TYPE_ATOM)
            LK.addWord(info, x)
        end
    end)
end

@testset "REC1 scanAtomsRecord: every kind of pl-rec.c, an atom after each" begin
    gd, ld = _re_db()
    a, b = _re_aw(ld, "a"), _re_aw(ld, "b")
    nil = ld.atom_nil_w
    f3 = LK.getKeyEx(ld, _re_put(ld, _ref("f", _res("x"), _res("y"), _res("z"))))
    value(v) = info -> LK._add_external_value(info, mk_gnd(_RE, v))
    atom_of(w) = info -> LK.addAtom(ld, info, w)
    scan(write) = _re_scan(ld, _re_after(_RE, f3, a, b, write))
    # the bytes are the writers' own: the first opcode of each says which kind was written
    op(write) = _re_written(_RE, write).code[1]
    kinds = (
        (LK.PL_TYPE_DICT, atom_of(LK.ATOM_dict), [LK.ATOM_dict]),
        (LK.PL_TYPE_NIL, atom_of(LK.ATOM_nil), [nil]),
        (LK.PL_TYPE_EXT_ATOM, atom_of(_re_aw(ld, "some_longer_name")), LK.word[]),
        (LK.PL_TYPE_EXT_WATOM, atom_of(LK.lookupUCSAtom(ld.atoms, UInt32[0x3b1, 0x3b2], 2)),
            LK.word[]),
        (LK.PL_TYPE_EXT_FLOAT, value(1.5), LK.word[]),
        (LK.PL_TYPE_FLOAT, info -> (info.external=false; LK.addFloat(info, 2.5)),
            LK.word[]),
        (LK.PL_TYPE_TAGGED_INTEGER, value(7), LK.word[]),
        (LK.PL_REC_MPZ, value(big(10)^30), LK.word[]),
        (LK.PL_REC_MPQ, value((big(10)^30 + 1) // big(7)), LK.word[]),
        (LK.PL_TYPE_STRING, value("some text"), LK.word[]),
        (LK.PL_TYPE_STRING, value("\u03b1\u03b2"), LK.word[])
    )
    for (code, write, found) in kinds
        @test op(write) == code
        @test scan(write) == [found; a; b]
    end
    # no writer of this port writes PL_TYPE_INTEGER (see `_add_external_value`): hand-written, as `addInt64` lays it
    @test scan(
        info -> begin
            LK.addOpCode(info, LK.PL_TYPE_INTEGER)
            LK.addInt64(info, typemax(Int64))
        end
    ) == [a, b]
    # hand-written: an arity, a size and that many bytes, as pl-rec.c's scan reads an ext. compound;
    # its one argument, the atom b, then the two atoms of the outer compound
    @test scan(
        info -> begin
            LK.addOpCode(info, LK.PL_TYPE_EXT_COMPOUND)
            LK.addSizeInt(info, 1)
            LK.addChars(info, 3, UInt8[0x66, 0x6f, 0x6f])
            LK.addOpCode(info, LK.PL_TYPE_ATOM)
            LK.addWord(info, b)
        end
    ) == [b, a, b]
end

@testset "REC1 scanAtomsRecord: records compiled from terms (compileTermToHeap)" begin
    gd, ld = _re_db()
    a, b, c = _re_aw(ld, "a"), _re_aw(ld, "b"), _re_aw(ld, "c")
    nil = ld.atom_nil_w
    rec(t::_RE) = LK.compileTermToHeap(ld, _re_put(ld, t), UInt32(0))
    x, y, z = _rev(), _rev(), _rev()
    # f(a,[b,c],X,1,Y,X,[],g(Z,Z)): the atoms a, b, c and [] twice (the end of [b,c] and the 7th argument)
    t1 = _ref("f", _res("a"), _rel(_res("b"), _res("c")), x, lk_gnd(_RE, 1), y, x,
        mk_nil(_RE),
        _ref("g", z, z))
    @test sort(_re_scan(ld, rec(t1))) == sort([a, b, c, nil, nil])
    # an atom-only record, a [] only, a variable only
    @test _re_scan(ld, rec(_res("a"))) == [a]
    @test _re_scan(ld, rec(mk_nil(_RE))) == [nil]
    @test _re_scan(ld, rec(_rev())) == LK.word[]
    # a flat compound: the order of the arguments
    @test _re_scan(ld, rec(_ref("p", _res("c"), _res("a"), _res("b")))) == [c, a, b]
    # the functor names are no atoms; integers, floats, strings, big numbers and rationals hold none
    t2 = _ref("f", lk_gnd(_RE, 1), _rev(), _ref("g", _rev(), lk_gnd(_RE, 2.5)),
        lk_gnd(_RE, "s"),
        lk_gnd(_RE, big"100000000000000000000"), lk_gnd(_RE, big(3) // big(4)),
        lk_gnd(_RE, 1 << 40),
        lk_gnd(_RE, -5))
    r2 = rec(t2)
    @test LK.PL_REC_VALUE in r2.code && !isempty(r2.values)      # the premise: values are in the code
    @test _re_scan(ld, r2) == LK.word[]
    t3 = _ref("f", lk_gnd(_RE, big"100000000000000000000"), _res("a"), lk_gnd(_RE, "s"),
        lk_gnd(_RE, 1 << 40), _res("b"), lk_gnd(_RE, 1.5))
    @test _re_scan(ld, rec(t3)) == [a, b]
    # a long list: every element atom, then [] (work accumulates over the cons cells)
    elems = [_res("a"), _res("b"), _res("c"), lk_gnd(_RE, 7), _res("a")]
    @test _re_scan(ld, rec(_rel(elems...))) == [a, b, c, a, nil]
end

@testset "REC1 scanAtomsRecord: a cyclic term (PL_REC_CYCLE)" begin
    gd, ld = _re_db()
    a = _re_aw(ld, "a")
    pvm = LK.PutVarMap()
    x = _rev()
    t1 = _re_put(ld, x, pvm)
    t2 = _re_put(ld, _ref("f", x, _res("a")), pvm)
    @test LK.PL_unify(ld, t1, t2)                           # X = f(X, a)
    rec = LK.compileTermToHeap(ld, t1, UInt32(0))
    @test LK.PL_REC_CYCLE in rec.code                       # the premise
    @test _re_scan(ld, rec) == [a]
end

@testset "REC1 recorded database rows (swipl 10.1.20): the paths release_record and erase run" begin
    gd, ld = _re_db()
    x, y, z = _rev(), _rev(), _rev()
    t = _ref("f", _res("a"), _rel(_res("b"), _res("c")), x, lk_gnd(_RE, 1), y, x,
        mk_nil(_RE),
        _ref("g", z, z))
    k = _res("k")
    st, ans = _re_kcall(gd, ld, "recordz", _RE[k, t, _rev()])
    @test st === :true
    r = ans[3]
    st, ans2 = _re_kcall(gd, ld, "recorded", _RE[k, _rev(), r])
    @test st === :true
    @test _re_enc(ans2[2]) == "f(a,[|](b,[|](c,[])),V0,1,V1,V0,[],g(V2,V2))"
    @test _re_kcall(gd, ld, "erase", _RE[r])[1] === :true
    @test _re_kcall(gd, ld, "recorded", _RE[k, _rev(), r])[1] === :false
    @test _re_kcall(gd, ld, "instance", _RE[r, _rev()])[1] === :false
    @test _re_kcall(gd, ld, "current_key", _RE[_rev()])[1] === :false
    # recorda f(A,B,A), recordz g(1.5,"s",big): the first answer of recorded/2 is f
    st, ans3 = _re_kcall(gd, ld, "recorda", _RE[k, _ref("f", x, y, x), _rev()])
    @test st === :true
    gt = _ref(
        "g", lk_gnd(_RE, 1.5), lk_gnd(_RE, "s"), lk_gnd(_RE, big"100000000000000000000")
    )
    st, ansg = _re_kcall(gd, ld, "recordz", _RE[k, gt, _rev()])
    @test st === :true
    st, ans4 = _re_kcall(gd, ld, "recorded", _RE[k, _rev()])
    @test st === :true && _re_enc(ans4[2]) == "f(V0,V1,V0)"
    st, ans5 = _re_kcall(gd, ld, "recorded", _RE[k, _rev(), ansg[3]])
    @test st === :true && _re_enc(ans5[2]) == "g(1.5,\"s\",100000000000000000000)"
    # erase every record, then no key (swipl: current_key(K) fails)
    @test _re_kcall(gd, ld, "current_key", _RE[_rev()])[1] === :true
    @test _re_kcall(gd, ld, "erase", _RE[ans3[3]])[1] === :true
    @test _re_kcall(gd, ld, "erase", _RE[ansg[3]])[1] === :true
    @test _re_kcall(gd, ld, "recorded", _RE[k, _rev()])[1] === :false
    @test _re_kcall(gd, ld, "current_key", _RE[_rev()])[1] === :false
end
