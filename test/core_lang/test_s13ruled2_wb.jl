# ORIGINAL: LK-ONLY — rows for named divergences (`# DIVERGES:`) of the core that a Prolog program can see and that had no row (S13RULED2),
# swipl-devel af9e2e7e. A row pins what the kernel does, so its value is written by hand; swipl 11.1.0's answer stands beside it, asked of
# swipl.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-modul.jl, src/pl-mutex.jl, src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# THE ORDER OF AN ENUMERATION. The C walks a hash table (pl-table.c) keyed by an atom, a functor or a pointer, so its order follows the
# addresses and handles of the run; the kernel answers in the order the things were made. The set of the answers is the same.
const _R2_ORDER = raw"""
% the order is that of upstream's table since S13ORDER2; it follows the atoms' numbers, so here the set
g_modules :-
    forall(member(M, [r2_mb, r2_ma, r2_mc, r2_me, r2_md]), assertz(M:r2_f(1))),
    findall(M, ( current_module(M), sub_atom(M, 0, _, _, r2_m) ), L),
    msort(L, [r2_ma, r2_mb, r2_mc, r2_md, r2_me]).
% the order follows the functors' numbers (S13ORDER2): the set
g_exports :-
    forall(member(N, [b, a, c, e, d]), ( assertz(r2_x:N), export(r2_x:(N/0)) )),
    module_property(r2_x, exports(L)),
    msort(L, [a/0, b/0, c/0, d/0, e/0]).
% the set, as above
g_keys :-
    forall(member(K, [r2_kb, r2_ka, r2_kc]), recordz(K, 1)),
    findall(K, ( current_key(K), atom(K), sub_atom(K, 0, _, _, r2_k) ), L),
    msort(L, [r2_ka, r2_kb, r2_kc]).
% the set, as above
g_records :-
    findall(K, ( recorded(K, 1), atom(K), sub_atom(K, 0, _, _, r2_k) ), L),
    msort(L, [r2_ka, r2_kb, r2_kc]).
r2_h(_, _).
r2_i(_, _).
r2_j(_, _).
% as swipl since S13ORDER2: the keys are characters
g_format :-
    format_predicate(z, r2_h(_, _)), format_predicate(y, r2_i(_, _)), format_predicate(x, r2_j(_, _)),
    findall(N, ( current_format_predicate(_, Q), strip_module(Q, _, H), functor(H, N, _) ), L),
    L == [r2_j, r2_i, r2_h].
% swipl: [r2_uc,r2_ua,r2_ub]
g_mutexes :-
    forall(member(A, [r2_ub, r2_ua, r2_uc]), mutex_create(_, [alias(A)])),
    findall(M, ( mutex_property(M, status(unlocked)), atom(M), sub_atom(M, 0, _, _, r2_u) ), L),
    L == [r2_ub, r2_ua, r2_uc].
% swipl: [r2_qc,r2_qa,r2_qb]
g_queues :-
    forall(member(A, [r2_qb, r2_qa, r2_qc]), message_queue_create(_, [alias(A)])),
    findall(A, ( message_queue_property(_, alias(A)), sub_atom(A, 0, _, _, r2_q) ), L),
    L == [r2_qb, r2_qa, r2_qc].
% swipl: [r2_sc,r2_se,r2_sa,r2_sb,r2_sd]
g_streams :-
    forall(member(A, [r2_sb, r2_sa, r2_sc, r2_se, r2_sd]), ( open_null_stream(S), set_stream(S, alias(A)) )),
    findall(A, ( stream_property(_, alias(A)), sub_atom(A, 0, _, _, r2_s) ), L),
    L == [r2_sb, r2_sa, r2_sc, r2_se, r2_sd].
% swipl: [r2_pb,r2_pa,r2_pc,r2_pe,r2_pd]
g_pflags :-
    forall(member(K, [r2_pb, r2_pa, r2_pc, r2_pe, r2_pd]), create_prolog_flag(K, 1, [])),
    findall(K, ( current_prolog_flag(K, _), sub_atom(K, 0, _, _, r2_p) ), L),
    L == [r2_pb, r2_pa, r2_pc, r2_pe, r2_pd].
% as swipl since S13CSTACK
g_function :- once(current_arithmetic_function(F)), F =@= abs(_).
"""

function _r2_load(program::String)
    gd = LK.PL_global_data{_R2}()
    ld = LK.PL_local_data{_R2}(gd)
    f = joinpath(mktempdir(), "s13ruled2.pl")
    write(f, program)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _r2_true(gd, ld, name::Symbol)::Bool
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_R2, name)), 0, LK.MODULE_user(gd))
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

@testset "an enumeration answers in the order the things were made" begin
    gd, ld = _r2_load(_R2_ORDER)
    # `g_keys` makes the records `g_records` finds
    @testset "$g" for g in (
        :g_modules,         # src/pl-modul.jl `pl_current_module2_va`
        :g_exports,         # src/pl-modul.jl `unify_export_list`
        :g_keys,            # src/pl-rec.jl `pl_current_key`
        :g_records,         # src/pl-rec.jl `pl_recorded`
        :g_format,          # src/os/pl-fmt.jl `pl_current_format_predicate2_va`
        :g_mutexes,         # src/pl-mutex.jl `_next_mutex`
        :g_queues,          # src/pl-thread.jl `next_enum_queue`
        :g_streams,         # src/os/pl-file.jl `pl_dstreams_properties2_va`
        :g_pflags,          # src/os/pl-prologflag.jl `pl_prolog_flag5`
        :g_function        # src/pl-arith.jl `pl_current_arithmetic_function1_va`
    )
        @test _r2_true(gd, ld, g)
    end
end

# THE TEXT OF AN ERRNO, AND THE DIGITS OF ~Ng (the last are swipl's, no divergence). The formal part of each error is swipl's.
const _R2_TEXTS = raw"""
:- multifile '$iri':iri_scheme_handler/2.
:- dynamic '$iri':iri_scheme_handler/2.
'$iri':iri_scheme_handler(rfoo, user:r2_handler).
r2_handler(_, _, _) :- fail.
% (a scheme is lower-case letters only, pl-file.c file_name_is_iri: with a digit in it the name is a file's)
% swipl prints the errno some earlier call left: 'Inappropriate ioctl for device', and after an open/3 of a file that is not there 'No such
% file or directory'
g_iri :-
    catch(open('rfoo://fail', read, _), error(E, context(_, Text)), true),
    E == existence_error(source_sink, 'rfoo://fail'), r2_no_error(Text).
% swipl 11.1.0: 'Invalid argument', what the printing of the warning before it left
g_tmp :-
    current_prolog_flag(tmp_dir, Old),
    set_prolog_flag(tmp_dir, '/no_such_s13r2'),
    catch(tmp_file(x, _), error(E, context(_, Text)), true),
    set_prolog_flag(tmp_dir, Old),
    E == existence_error(temporary_file, x), Text == 'No such file or directory'.
% 1.005 and a bit: GMP takes two limbs of the number for three digits, so the bit counts up to 2^-64. All five are true in swipl 11.1.0
g_cut_same :-
    X is 1005r1000 + 1 rdiv (2**64), format(atom(A), "~3g", [X]), A == '1.01'.
g_cut :-
    X is 1005r1000 + 1 rdiv (2**65), format(atom(A), "~3g", [X]), A == '1'.
g_cut_big_same :-
    X is 1005*10**16 + 1, format(atom(A), "~3g", [X]), A == '1.01e+19'.
g_cut_big :-
    X is -1005*10**40 - 1, format(atom(A), "~3g", [X]), A == '-1e+43'.
g_digits :-
    X is 2**100, Y is 1 rdiv 10**400,
    format(atom(A), "~0g|~20g|~40g|~3G|~4g|~20g", [X, X, X, X, Y, -2r3]),
    A == '1e+30|1.2676506002282294015e+30|1267650600228229401496703205376|1.27E+30|1e-400|-0.66666666666666666667',
    format(atom(B), "~300g", [1r3]), atom_length(B, 302), \+ ( sub_atom(B, P, 1, _, C), P > 1, C \== '3' ).
"""

@testset "the text of an error that has no errno of its own; the digits of ~Ng" begin
    gd, ld = _r2_load(_R2_TEXTS * "r2_no_error('$(Base.Libc.strerror(0))').\n")
    @testset "$g" for g in (
        :g_iri,             # src/os/pl-file.jl `openStream`
        :g_tmp,             # src/os/pl-os.jl `temporary_entry`
        :g_cut_same, :g_cut, :g_cut_big_same, :g_cut_big, :g_digits        # src/os/pl-fmt.jl `_fmt_mpq_g!`, `_fmt_mpz_g!`
    )
        @test _r2_true(gd, ld, g)
    end
end
