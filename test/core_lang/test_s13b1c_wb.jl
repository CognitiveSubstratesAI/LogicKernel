# ORIGINAL: S13B1C — the atom collector (`pl_garbage_collect_atoms`, src/pl-fli.jl) and the blob of a stream, on every term type:
#   * a stream blob nothing holds is released and freed: the stream loses the blob's reference and stays open and known;
#   * with the flag `agc_close_streams` a stream that lost its last reference is closed, with a warning; an alias counts as one;
#   * a clause, a record, a global variable, a trie and a message queue keep the blob they hold.
# The counts are not visible from Prolog: the expected values are read from pl-file.c:733-801 at the pin 18168e629eab. swipl 10.1.20 prints
# the same warning: `set_prolog_flag(agc_close_streams, true), (open(F, write, _), fail ; true), garbage_collect_atoms`.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom collector and stream blobs: src/pl-fli.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B1CT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _b1c_new()
    gd = LK.PL_global_data{_B1CT}()
    ld = LK.PL_local_data{_B1CT}(gd)
    ld.GD = gd
    return gd, ld
end

"Whether the atom of the word `w` is still a valid stream blob."
function _b1c_alive(ld, w::UInt64)::Bool
    a = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return LK.ATOM_IS_VALID(@atomic a.references) && a.type.name == "stream"
end

"One collection, which answers true and frees at least the loose text atom made for it."
function _b1c_collect!(gd, ld)
    n = gd.atoms.gc
    LK._atom_word!(ld, lk_sym(_B1CT, Symbol("s13b1c_loose_$(n)")))
    @atomic ld.atoms_unregistering = 0
    # the scan goes AGC_LOCAL_MARGIN words above lTop (pl-gc.c markAtomsOnLocalStack): what the calls before left there would keep its atom
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    before = gd.atoms.collected
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == n + 1 && gd.atoms.collected > before
    return nothing
end

"A new open file stream at `path`."
function _b1c_open(path::String, mode::String="w")
    s, _ = LK.Sopen_file(path, mode)
    return s
end

"The word of the blob of `s`, which no stack holds."
function _b1c_blob(ld, s)::UInt64
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, t, s)
    w = LK.blob_handle(LK.PL_get_atom(ld, t))
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    return w
end

@testset "released: the blob of an open stream (release_stream_ref, pl-file.c:788-801); the stream stays open" begin
    gd, ld = _b1c_new()
    s = _b1c_open(joinpath(mktempdir(), "x"))
    r0 = s.references[]
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, t, s)
    w = LK.blob_handle(LK.PL_get_atom(ld, t))
    @atomic ld.atoms_unregistering = 0
    @test s.references[] == r0 + 1                                    # acquire_stream_ref
    _b1c_collect!(gd, ld)                                           # held by a term reference
    @test _b1c_alive(ld, w) && s.references[] == r0 + 1
    LK.PL_put_atom(ld, t, lk_sym(_B1CT, Symbol("[]")))
    @atomic ld.atoms_unregistering = 0
    _b1c_collect!(gd, ld)
    @test !_b1c_alive(ld, w) && s.references[] == r0
    @test s.magic == LK.SIO_MAGIC && gd.stream_table[s.context] === s       # `agc_close_streams` is false by default
    _b1c_collect!(gd, ld)                                           # not released twice
    @test s.references[] == r0
    # the stream gets a new blob when it is asked for, which names it
    @test LK.PL_put_variable(ld, t) && LK.PL_unify_stream(ld, t, s)
    @test s.references[] == r0 + 1
    @test LK.get_stream_handle(ld, LK.PL_get_atom(ld, t), LK.SH_ERRORS) === s
    @test LK.closeStream(ld, s)
end

@testset "released: the blob of a closed stream, and a stream pair (both sides)" begin
    gd, ld = _b1c_new()
    dir = mktempdir()
    s = _b1c_open(joinpath(dir, "x"))
    w = _b1c_blob(ld, s)
    n = s.context
    @test LK.closeStream(ld, s) && s.erased && gd.stream_table[n] === nothing
    @test s.references[] == 1 | LK.SIO_REF_CLOSED && gd.stream_erased[n] === s            # the blob's `IOSTREAM *`
    _b1c_collect!(gd, ld)
    @test !_b1c_alive(ld, w) && gd.stream_table[n] === nothing
    @test s.references[] == LK.SIO_REF_CLOSED && !haskey(gd.stream_erased, n)         # unallocStream()

    out = _b1c_open(joinpath(dir, "y"))
    in = _b1c_open(joinpath(dir, "x"), "r")
    ri, ro = in.references[], out.references[]
    fid = LK.PL_open_foreign_frame(ld)
    p = LK.PL_new_term_refs(ld, 3)
    ctx = LK.control_t{_B1CT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.PL_unify_stream(ld, p + 1, in) && LK.PL_unify_stream(ld, p + 2, out)
    @test LK.pl_stream_pair3_va(ld, p, 3, ctx) == LK.FTRUE
    w = LK.blob_handle(LK.PL_get_atom(ld, p))
    @test in.references[] == ri + 2 && out.references[] == ro + 2       # its own blob and the pair
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    _b1c_collect!(gd, ld)
    @test !_b1c_alive(ld, w) && in.references[] == ri && out.references[] == ro
    @test LK.closeStream(ld, in) && LK.closeStream(ld, out)
end

@testset "released: a stream pair closed before it is collected; a second holder keeps the closed stream" begin
    gd, ld = _b1c_new()
    dir = mktempdir()
    touch(joinpath(dir, "x"))
    out = _b1c_open(joinpath(dir, "y"))
    in = _b1c_open(joinpath(dir, "x"), "r")
    fid = LK.PL_open_foreign_frame(ld)
    p = LK.PL_new_term_refs(ld, 3)
    ctx = LK.control_t{_B1CT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.PL_unify_stream(ld, p + 1, in) && LK.PL_unify_stream(ld, p + 2, out)
    @test LK.pl_stream_pair3_va(ld, p, 3, ctx) == LK.FTRUE
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    LK.Sacquire(out)                                                # another holder
    ni, no = in.context, out.context
    @test LK.closeStream(ld, in) && LK.closeStream(ld, out)
    @test gd.stream_erased[ni] === in && gd.stream_erased[no] === out
    _b1c_collect!(gd, ld)                                           # the pair and both own blobs
    @test in.references[] == LK.SIO_REF_CLOSED && !haskey(gd.stream_erased, ni)
    @test LK.SIO_REF_COUNT(out.references[]) == 1 && gd.stream_erased[no] === out
    @test LK.Srelease(out, ld)                                      # erased and the last
end

# Read from the C of 10.1.21 (the swipl on PATH is 10.1.20): unlink_stream_pair only tries L_FILE; compare_stream_ref.
@testset "10.1.21: the release of a pair is refused while L_FILE is busy, that of one open stream is not" begin
    gd, ld = _b1c_new()
    dir = mktempdir()
    touch(joinpath(dir, "x"))
    out = _b1c_open(joinpath(dir, "y"))
    in = _b1c_open(joinpath(dir, "x"), "r")
    wo, wi = _b1c_blob(ld, out), _b1c_blob(ld, in)
    pair = LK.stream_ref(in.context, out.context)
    LK.acquire_stream_ref(gd, pair)
    n = (in.references[], out.references[])
    LK.PL_LOCK(gd, LK.L_FILE)
    try
        @test !LK.release_stream_ref(ld, pair)
        @test (in.references[], out.references[]) == n
        LK.Sacquire(in)
        @test LK.release_stream_ref(ld, LK.stream_ref(in.context, 0)) &&
            in.references[] == n[1]
    finally
        LK.PL_UNLOCK(gd, LK.L_FILE)
    end
    @test LK.release_stream_ref(ld, pair)
    @test (in.references[], out.references[]) == n .- 1
    @test LK.stream_blob.compare === LK.compare_stream_ref
    # `in` is a handle with a read stream, `out` one without: no read stream sorts first
    @test LK.compare_stream_ref(ld, wo, wi) == -1 && LK.compare_stream_ref(ld, wi, wo) == 1
    @test LK.compare_stream_ref(ld, wi, wi) == 0
    @test LK.closeStream(ld, in) && LK.closeStream(ld, out)
end

@testset "agc_close_streams: the collector closes a stream nothing holds and warns (gc_close_stream, pl-file.c:758-785)" begin
    gd, ld = _b1c_new()
    errio = IOBuffer()
    serr = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errio)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
    dir = mktempdir()
    s = _b1c_open(joinpath(dir, "x"))
    LK.Sfputs("text", s)
    _b1c_blob(ld, s)
    n = s.context
    named = _b1c_open(joinpath(dir, "y"))                           # its alias counts a reference (aliasStream)
    LK.aliasStream(ld, gd, named, lk_sym(_B1CT, :s13b1c_alias))
    w = _b1c_blob(ld, named)
    locked = _b1c_open(joinpath(dir, "z"))
    # `Slock` counts a reference and `Sunlock` gives it back (pl-stream.c:339, :382), so this stream is closed too
    r0 = locked.references[]
    @test LK.Slock(locked) == 0 && locked.references[] == r0 + 1
    @test LK.Sunlock(locked) == 0 && locked.references[] == r0
    _b1c_blob(ld, locked)
    nl = locked.context
    rerr = serr.references[]
    _b1c_collect!(gd, ld)
    @test s.magic != LK.SIO_MAGIC && gd.stream_table[n] === nothing
    @test read(joinpath(dir, "x"), String) == "text"                # closing wrote the buffer out
    @test !_b1c_alive(ld, w) && named.magic == LK.SIO_MAGIC && named.references[] == 1
    @test locked.magic != LK.SIO_MAGIC && gd.stream_table[nl] === nothing
    @test serr.locks == 0 && serr.references[] == rerr                # the warning's Slock(Serror) and Sunlock(Serror)
    LK.Sflush(serr)
    @test sort(split(String(take!(errio)), '\n'; keepempty=false)) ==
        sort(["WARNING: AGC: closed <stream>(0x$(string(k; base=16)))" for k in (n, nl)])
    @test LK.closeStream(ld, named)
end

const _B1C_PROGRAM = raw"""
:- dynamic kept/1.
new(S) :- s13b1c_file(F), open(F, write, S).
put_clause :- new(S), assertz(kept(S)).
get_clause :- kept(S), is_stream(S).
put_record :- new(S), recordz(s13b1c_key, h(S)).
get_record :- recorded(s13b1c_key, h(S)), is_stream(S).
put_global :- new(S), nb_setval(s13b1c_var, S).
get_global :- nb_getval(s13b1c_var, S), is_stream(S).
put_trie :- new(S), trie_new(T), trie_insert(T, h(S)), nb_setval(s13b1c_trie, T).
get_trie :- nb_getval(s13b1c_trie, T), trie_gen(T, h(S)), is_stream(S).
put_queue :- new(S), message_queue_create(s13b1c_queue), thread_send_message(s13b1c_queue, h(S)).
get_queue :- thread_peek_message(s13b1c_queue, h(S)), is_stream(S).
put_nothing :- new(_).
drop_global :- nb_setval(s13b1c_var, []).
"""

function _b1c_true(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_B1CT, Symbol(name))), 0, LK.MODULE_user(gd)
    )
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    return rc
end

@testset "a stream blob a program stored is kept, and the stream with it, also under agc_close_streams" begin
    gd, ld = _b1c_new()
    errio = IOBuffer()
    serr = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errio)
    dir = mktempdir()
    f = joinpath(dir, "s13b1c.pl")
    write(f, _B1C_PROGRAM * "s13b1c_file('$(joinpath(dir, "out"))').\n")
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
    _b1c_collect!(gd, ld)                                           # what loading left
    LK.Sflush(serr)
    take!(errio)
    @testset "$holder" for holder in ("clause", "record", "global", "trie", "queue")
        @test _b1c_true(gd, ld, "put_$holder")
        s = last(gd.stream_table)
        @test s !== nothing && s.references[] == 1                    # the blob's
        _b1c_collect!(gd, ld)
        @test s.references[] == 1 && s.magic == LK.SIO_MAGIC
        @test _b1c_true(gd, ld, "get_$holder")
        if holder == "global"
            @test _b1c_true(gd, ld, "drop_global")
            _b1c_collect!(gd, ld)
            @test s.magic != LK.SIO_MAGIC
            LK.Sflush(serr)
            @test startswith(String(take!(errio)), "WARNING: AGC: closed <stream>(0x")
        end
    end
    @test _b1c_true(gd, ld, "put_nothing")                          # the counter-case: a stream the program dropped
    s = last(gd.stream_table)
    _b1c_collect!(gd, ld)
    @test s.magic != LK.SIO_MAGIC
    LK.Sflush(serr)
    @test count("WARNING", String(take!(errio))) == 1
end
