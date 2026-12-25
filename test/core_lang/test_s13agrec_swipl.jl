# ORIGINAL: cases of the atom references of recorded terms (pl-rec.c, pl-fli.c; AGREC); upstream has no unit test of them.
# test/core_lang/test_s13agrec_swipl.jl — S13AGREC: which holders of a record count its atoms, and when they give them back.
#   * ROWS, as a program: each `t_<id>(R)` answers the changes of `'$atom_references'/2` around one operation. The pins with no
#     "kernel differs" note are swipl 10.1.20's answers for the same clauses.
#   * KNOWN DIFFERENCE (t_push): a record here has no `references`: every holder `PL_duplicate_record` made takes its own atom
#     references (src/pl-fli.jl), where upstream counts a record's atoms once. The row pins the kernel's answer, swipl's beside it:
#     after the push the global flag and the saved value hold the one record (the thread's own copy of the flag has the new value).
#   * the white-box cases have no swipl predicate: expected values are written from pl-rec.c at the pin.
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ARC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_arc_sym(s::String) = lk_sym(_ARC, Symbol(s))

function _arc_refs(ld, a)
    rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(LK._atom_word!(ld, a)))
    return LK.ATOM_REF_COUNT(@atomic rec.references)
end

const _ARC_PROGRAM = raw"""
agr_n(A, N) :- '$atom_references'(A, N).
t_recorda(R) :- atom_codes(A, "agr_rec"), agr_n(A, N0), recorda(agr_k, f(A, A), Ref), agr_n(A, N1), erase(Ref), agr_n(A, N2),
    D1 is N1-N0, D2 is N2-N0, R = c(D1, D2).
t_flag(R) :- atom_codes(A, "agr_flg"), agr_n(A, N0), create_prolog_flag(agr_tf, f(A), []), agr_n(A, N1),
    set_prolog_flag(agr_tf, g(b)), agr_n(A, N2), D1 is N1-N0, D2 is N2-N0, R = c(D1, D2).
t_push(R) :- atom_codes(A, "agr_push"), agr_n(A, N0), create_prolog_flag(agr_pf, f(A), []), agr_n(A, N1),
    push_prolog_flag(agr_pf, g(b)), agr_n(A, N2), pop_prolog_flag(agr_pf), agr_n(A, N3),
    D1 is N1-N0, D2 is N2-N0, D3 is N3-N0, R = c(D1, D2, D3).
t_findall(R) :- atom_codes(A, "agr_fa"), agr_n(A, N0), findall(X-A, (X = A ; X = A), _), agr_n(A, N1), D1 is N1-N0, R = c(D1).
t_queue(R) :- atom_codes(A, "agr_q"), message_queue_create(Q), agr_n(A, N0), thread_send_message(Q, f(A)), agr_n(A, N1),
    thread_get_message(Q, _), agr_n(A, N2), message_queue_destroy(Q), D1 is N1-N0, D2 is N2-N0, R = c(D1, D2).
t_fast(R) :- atom_codes(A, "agr_fast"), agr_n(A, N0), fast_term_serialized(f(A), S), fast_term_serialized(T, S), agr_n(A, N1),
    T = f(A), D1 is N1-N0, R = c(D1).
t_trie(R) :- atom_codes(A, "agr_tr"), trie_new(T), agr_n(A, N0), trie_insert(T, k, f(A)), agr_n(A, N1),
    trie_delete(T, k, _), agr_n(A, N2), D1 is N1-N0, D2 is N2-N0, R = c(D1, D2).
t_fastrec(R) :- atom_codes(A, "agr_fr"), agr_n(A, N0), '$fast_record'(f(A), P), agr_n(A, N1), '$fast_recorded'(P, _), agr_n(A, N2),
    D1 is N1-N0, D2 is N2-N0, R = c(D1, D2).
"""

# id => the answer's arguments
const _ARC_PINS = [
    "t_recorda" => [2, 0],          # one reference for each occurrence in the record; erase/1 gives them back
    "t_flag" => [1, 0],             # a term flag's value; the old record is erased when it is replaced
    "t_push" => [1, 2, 2],          # kernel differs: swipl answers c(1,1,2)
    "t_findall" => [0],             # R_NOLOCK (pl-bag.c)
    "t_queue" => [0, 0],            # R_NOLOCK (pl-thread.c)
    "t_fast" => [0],                # an external record counts nothing; reading it gives its own references back
    "t_trie" => [1, 0],             # a trie node's value record
    "t_fastrec" => [1, 1]          # '$fast_record' is never freed
]

function _arc_row(gd, ld, name::String)
    proc = LK.isCurrentProcedure(sym_key(_arc_sym(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ans = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        r = only(lk_answers(ld, a))
        Int[lk_value(child(r, i)) for i in 2:nchildren(r)]
    else
        "no answer ($rc)"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

@testset "atom references of the holders of a record (rows)" begin
    gd = LK.PL_global_data{_ARC}()
    ld = LK.PL_local_data{_ARC}(gd)
    mktempdir() do dir
        path = joinpath(dir, "s13agrec.pl")
        write(path, _ARC_PROGRAM)
        st, _ = LK.load_file!(gd, ld, path)
        @test st === :ok
        for (name, want) in _ARC_PINS
            @testset "$name" begin
                @test _arc_row(gd, ld, name) == want
            end
        end
    end
end

# a term reference holding f(A)
function _arc_term(ld, a)
    t = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, t + 1, mk_expr(_ARC, _ARC[_arc_sym("f"), a]), LK.PutVarMap())
    return t
end

_arc_engine() = (gd=LK.PL_global_data{_ARC}(); (gd, LK.PL_local_data{_ARC}(gd)))

@testset "PL_record, PL_duplicate_record, PL_erase: each holder's references (pl-fli.c)" begin
    _, ld = _arc_engine()
    fid = LK.PL_open_foreign_frame(ld)
    a = _arc_sym("agr_dup")
    t = _arc_term(ld, a)
    n = _arc_refs(ld, a)
    r = LK.PL_record(ld, t)
    @test _arc_refs(ld, a) == n + 1
    @test LK.PL_duplicate_record(ld, r) === r
    @test _arc_refs(ld, a) == n + 2
    LK.PL_erase(ld, r)
    @test _arc_refs(ld, a) == n + 1
    LK.PL_erase(ld, r)
    @test _arc_refs(ld, a) == n
    # not made with R_DUPLICATE: no second holder
    s = LK.compileTermToHeap(ld, t, UInt32(0))
    @test LK.PL_duplicate_record(ld, s) === nothing
    @test _arc_refs(ld, a) == n + 1
    LK.PL_erase(ld, s)
    @test _arc_refs(ld, a) == n
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "R_NOLOCK: nothing registered, nothing given back (pl-rec.c)" begin
    _, ld = _arc_engine()
    fid = LK.PL_open_foreign_frame(ld)
    a = _arc_sym("agr_nolock")
    t = _arc_term(ld, a)
    n = _arc_refs(ld, a)
    r = LK.compileTermToHeap(ld, t, LK.R_NOLOCK)
    @test _arc_refs(ld, a) == n
    LK.PL_erase(ld, r)
    @test _arc_refs(ld, a) == n
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "free_fastheap gives a fast heap term's references back (pl-copyterm.c)" begin
    _, ld = _arc_engine()
    fid = LK.PL_open_foreign_frame(ld)
    a = _arc_sym("agr_fheap")
    t = _arc_term(ld, a)
    n = _arc_refs(ld, a)
    h = LK.term_to_fastheap(ld, t)
    @test _arc_refs(ld, a) == n + 1
    LK.free_fastheap(ld, h)
    @test _arc_refs(ld, a) == n
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "unallocRecordList leaves the atom references (R_NOLOCK, pl-rec.c)" begin
    gd, ld = _arc_engine()
    fid = LK.PL_open_foreign_frame(ld)
    a = _arc_sym("agr_unalloc")
    t = _arc_term(ld, a)
    n = _arc_refs(ld, a)
    k = LK._atom_word!(ld, _arc_sym("agr_key"))
    @test LK.PL_record_az(ld, k, t, 0, LK.RECORDA)
    @test _arc_refs(ld, a) == n + 1
    LK.cleanupRecords(gd)
    @test _arc_refs(ld, a) == n + 1
    LK.PL_close_foreign_frame(ld, fid)
end
