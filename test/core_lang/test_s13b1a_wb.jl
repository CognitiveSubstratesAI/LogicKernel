# ORIGINAL: S13B1A — the first part of the `release` step of the atom collector (`pl_garbage_collect_atoms`, src/pl-fli.jl), on every
# term type:
#   * where the collector may differ meanwhile: a blob whose `release` answers false survives where a text atom goes;
#   * a call collects beside a second thread that runs (a real one, made by thread_create/3; it polls), as without one;
#   * the blob types that are released: the object of a blob nothing holds is released once, by the first collection, and its atom goes;
#     a blob a stack holds keeps both.
# Not visible from Prolog, or refused by the kernel only: the expected values are read from pl-atom.c at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the release step of the atom collector: src/pl-fli.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _b1_new()
    gd = LK.PL_global_data{_B1T}()
    ld = LK.PL_local_data{_B1T}(gd)
    ld.GD = gd
    return gd, ld
end

_b1_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

"The word of a new text atom named `name` that nothing holds."
function _b1_loose(ld, name::String)::UInt64
    w = LK._atom_word!(ld, lk_sym(_B1T, Symbol(name)))
    @test LK.ATOM_REF_COUNT(@atomic _b1_rec(ld, w).references) == 0
    return w
end

"Whether the atom of the word `w` is still a valid one of the type named `type`."
function _b1_alive(ld, w::UInt64, type::String)::Bool
    a = _b1_rec(ld, w)
    return LK.ATOM_IS_VALID(@atomic a.references) && a.type.name == type
end

"One collection, which answers true and frees the loose text atom made for it: no case passes when nothing runs."
function _b1_collect!(gd, ld)
    n = gd.atoms.gc
    loose = _b1_loose(ld, "s13b1a_loose_$(n)")
    @atomic ld.atoms_unregistering = 0                              # the engine protects the atom it looked up last
    # the scan goes AGC_LOCAL_MARGIN words above lTop (pl-gc.c markAtomsOnLocalStack): what a goal before left there would keep its atom
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == n + 1 && !_b1_alive(ld, loose, "text")
    return nothing
end

"The word of a new blob of the type `type` that has no reference and that no stack holds."
function _b1_blob(ld, type)::UInt64
    b = LK.PL_new_blob(ld, UInt8[7, 8, 9], 3, type)
    w = LK.blob_handle(b)
    LK.PL_unregister_atom(ld.atoms, w, ld)
    @atomic ld.atoms_unregistering = 0
    @test LK.ATOM_REF_COUNT(@atomic _b1_rec(ld, w).references) == 0
    return w
end

_b1_refuse(ld, w)::Bool = false

@testset "a blob whose release answers false survives, a text atom goes (pl-atom.c invalidateAtom)" begin
    gd, ld = _b1_new()
    w = _b1_blob(
        ld,
        LK.PL_blob_t(
            LK.PL_BLOB_UNIQUE,
            "s13b1a_kept",
            _b1_refuse,
            nothing,
            nothing,
            nothing,
            nothing,
            nothing
        )
    )
    _b1_collect!(gd, ld)
    @test _b1_alive(ld, w, "s13b1a_kept")
    @test _b1_rec(ld, w).name[1:3] == UInt8[7, 8, 9]
    _b1_collect!(gd, ld)                                            # and a second one finds it as it was
    @test _b1_alive(ld, w, "s13b1a_kept")
end

"Call `f` with a new term reference on a frame of its own: what it leaves on the stacks is dropped."
function _b1_framed(f, ld)
    fid = LK.PL_open_foreign_frame(ld)
    r = f(LK.PL_new_term_ref(ld))
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    return r
end

"A term reference that holds the blob term `id`."
function _b1_held(ld, id)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, id)
    @atomic ld.atoms_unregistering = 0
    return t
end

"Drop what `t` holds."
function _b1_drop!(ld, t)
    LK.PL_put_atom(ld, t, lk_sym(_B1T, Symbol("[]")))
    @atomic ld.atoms_unregistering = 0
    return nothing
end

_b1_warnings(ld) = count(m -> occursin("garbage collected", LK.sym_text(m[2])), ld.messages)

@testset "released: an anonymous mutex (release_mutexref, pl-mutex.c:70-101)" begin
    gd, ld = _b1_new()
    ts = gd.thread
    m = LK.mutexCreate(ld, nothing)
    k = LK.mutexCreate(ld, nothing)                                 # held by a term reference
    o = LK.mutexCreate(ld, nothing)                                 # owned by this thread when it is dropped
    named = LK.mutexCreate(ld, lk_sym(_B1T, :s13b1a_mutex))
    @atomic ld.atoms_unregistering = 0
    wm, wk, wo = LK.blob_handle(m.id), LK.blob_handle(k.id), LK.blob_handle(o.id)
    t = _b1_held(ld, k.id)
    @test LK.PL_mutex_lock(ld, o)
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, wm, "mutex") && ts.mutex_refs[m.serial] === nothing
    @test LK.lookupHTable(ts.mutex_table, LK.sym_key(m.id)) == 0 && !m.initialized
    @test !_b1_alive(ld, wo, "mutex") && ts.mutex_refs[o.serial] === nothing &&
        !o.mutex.locked
    @test _b1_warnings(ld) == 1                                     # the one that was owned
    @test _b1_alive(ld, wk, "mutex") && ts.mutex_refs[k.serial] === k && k.initialized
    @test ts.mutex_refs[named.serial] === named
    _b1_collect!(gd, ld)                                            # nothing is released twice
    @test _b1_warnings(ld) == 1
    @test ts.mutex_refs[k.serial] === k
    _b1_drop!(ld, t)
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, wk, "mutex") && ts.mutex_refs[k.serial] === nothing
    n = LK.mutexCreate(ld, nothing)                                 # the slots of the table are used again
    @test ts.mutex_refs[n.serial] === n && _b1_alive(ld, LK.blob_handle(n.id), "mutex")
end

const _B1_PROGRAM = raw"""
drop_queue :-
    message_queue_create(Q), atom_concat(s13b1a_in_, queue, A), thread_send_message(Q, m(A)), fail.
drop_queue.
alone :- garbage_collect_atoms.
beside(F) :-
    thread_create(( repeat, thread_peek_message(s13b1a_go), ! ), Id, []),
    catch(( garbage_collect_atoms, F = none ), error(not_implemented(feature, F), _), true),
    thread_send_message(Id, s13b1a_go),
    thread_join(Id, S), S == true.
beside :- beside(F), F == none.
"""

function _b1_true(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_B1T, Symbol(name))), 0, LK.MODULE_user(gd)
    )
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

"A new database with `_B1_PROGRAM` loaded."
function _b1_program()
    gd, ld = _b1_new()
    f = joinpath(mktempdir(), "s13b1a.pl")
    write(f, _B1_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

@testset "released: an anonymous message queue (release_message_queue_ref, pl-thread.c:5490-5510)" begin
    gd, ld = _b1_program()
    ts = gd.thread
    q = _b1_framed(t -> LK.unlocked_message_queue_create(ld, t, 0), ld)
    i = findfirst(r -> r === q, ts.queue_refs)
    w = LK.blob_handle(q.id)
    t = _b1_held(ld, q.id)
    _b1_collect!(gd, ld)                                            # held by a term reference
    @test _b1_alive(ld, w, "message_queue") && ts.queue_refs[i] === q && q.initialized
    _b1_drop!(ld, t)
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, w, "message_queue") && ts.queue_refs[i] === nothing &&
        !q.initialized
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(q.id)) == 0
    _b1_collect!(gd, ld)                                            # its slot is empty: not released twice
    @test ts.queue_refs[i] === nothing

    # a queue a program dropped with a message in it: the atom of the message is free once the queue is gone
    a = _b1_loose(ld, "s13b1a_in_queue")
    @test _b1_true(gd, ld, "drop_queue")
    @atomic ld.atoms_unregistering = 0
    q2 = ts.queue_refs[end]
    @test q2 !== nothing && q2.size == 1
    _b1_collect!(gd, ld)
    @test ts.queue_refs[end] === nothing && !q2.initialized
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, a, "text")
end

@testset "a new handle has no reference but the holder's: PL_unify_blob and PL_put_blob drop lookupBlob's (pl-fli.c:4375-4398)" begin
    gd, ld = _b1_new()
    nrefs(w) = LK.ATOM_REF_COUNT(@atomic _b1_rec(ld, w).references)
    word(t) = LK.blob_handle(LK.PL_get_atom(ld, t))
    # each case: the type's name and a call that makes its blob in the term reference it is given
    l = LK.acquireLocale(LK.new_locale(_B1T, gd.locale.default_locale))
    z = LK.zipper("/x/s13b1b.zip")
    s = LK.Sopen_string(Vector{UInt8}(codeunits("s13b1b")), 6, "r")
    k = LK._atom_word!(ld, lk_sym(_B1T, :s13b1b_key))
    function record!(t)
        v = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, v, lk_sym(_B1T, :s13b1b_value))
        return LK.PL_record_az(ld, k, v, t, LK.RECORDZ)
    end
    @testset "$type" for (type, make!) in (
        ("locale", t -> LK.unifyLocale(gd, ld, t, l, false)),
        ("record", record!),
        ("zipper", t -> LK.unify_zipper(gd, ld, t, z, LK.zipper[])),
        ("stream", t -> LK.unify_stream_ref(ld, t, s))
    )
        t = LK.PL_new_term_ref(ld)
        @test make!(t)
        w = word(t)
        @test _b1_alive(ld, w, type) && nrefs(w) == 0
        # a unification that fails drops it as well; a stream raises there instead
        u = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, u, lk_sym(_B1T, :s13b1b_other))
        type in ("locale", "zipper") && @test !make!(u)
        @test nrefs(w) == 0
    end
    # the second handle of one stream is the first: the reference of the second look-up goes too
    t1, t2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.unify_stream_ref(ld, t1, s) && LK.unify_stream_ref(ld, t2, s)
    @test word(t1) == word(t2) && nrefs(word(t1)) == 0
    # the term of a stream in the place of a read error (unify_location)
    a = LK._stream_or_alias_term(ld, s)
    @test LK.blob_handle(a) == word(t1) && nrefs(word(t1)) == 0
    # stream_pair/3 on two open streams
    p = LK.PL_new_term_refs(ld, 3)
    out = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    ctx = LK.control_t{_B1T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.unify_stream_ref(ld, p + 1, s) && LK.unify_stream_ref(ld, p + 2, out)
    @test LK.pl_stream_pair3_va(ld, p, 3, ctx) == LK.FTRUE
    @test _b1_alive(ld, word(p), "stream") && nrefs(word(p)) == 0
    @atomic ld.atoms_unregistering = 0
end

"A locale with the decimal point `point` and its blob, which nothing holds: the locale and the word of the blob."
function _b1_locale(gd, ld, point::String)
    l = LK.new_locale(_B1T, gd.locale.default_locale)
    l.decimal_point = point
    @test _b1_framed(t -> LK.unifyLocale(gd, ld, t, l, false), ld)
    return l, LK.blob_handle(l.symbol)
end

@testset "released: a locale (release_locale_ref, pl-locale.c:304-317)" begin
    gd, ld = _b1_new()
    l, w = _b1_locale(gd, ld, "!")
    k, wk = _b1_locale(gd, ld, "?")                                 # held by a term reference
    t = _b1_held(ld, k.symbol)
    @test l.references[] == 1 && k.references[] == 1                # the blob's own
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, w, "locale") && l.references[] == 0
    @test l.magic == 0 && l.decimal_point == ""                     # free_locale
    @test _b1_alive(ld, wk, "locale") && k.symbol !== nothing && k.decimal_point == "?"
    _b1_drop!(ld, t)
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, wk, "locale") && k.magic == 0
    # S13HOLD6: the slot of the number goes with the locale (upstream: `PL_free(l)`), and a second release finds nothing to do
    @test gd.locale.refs[l.serial] === nothing && gd.locale.refs[k.serial] === nothing
    @test gd.locale.refs[gd.locale.default_locale.serial] === gd.locale.default_locale
end

@testset "S13HOLD6: a locale whose last reference is a stream's goes with it (Ssetlocale pl-stream.c:1953-1971: releaseLocale(lo))" begin
    gd, ld = _b1_new()
    # closed by an engine
    l, w = _b1_locale(gd, ld, "!")
    s = LK.Sopen_string(Vector{UInt8}(codeunits("s13hold6")), 8, "r")
    LK.Ssetlocale(s, LK._locale_snapshot(gd, l))
    _b1_collect!(gd, ld)
    @test l.symbol === nothing && gd.locale.refs[l.serial] === l
    @test LK.S__close(s, 0, ld) == 0
    @test l.references[] == 0 && l.magic == 0 && gd.locale.refs[l.serial] === nothing
    # replaced: the old locale goes, the new one stays
    a, _ = _b1_locale(gd, ld, "a")
    b, _ = _b1_locale(gd, ld, "b")
    s = LK.Sopen_string(Vector{UInt8}(codeunits("s13hold6")), 8, "r")
    LK.Ssetlocale(s, LK._locale_snapshot(gd, a))
    _b1_collect!(gd, ld)                                            # both blobs go: b is freed, a has the stream
    @test gd.locale.refs[b.serial] === nothing && gd.locale.refs[a.serial] === a
    c, _ = _b1_locale(gd, ld, "c")
    LK.free_stream_locale(ld, LK.Ssetlocale(s, LK._locale_snapshot(gd, c)))
    @test a.magic == 0 && gd.locale.refs[a.serial] === nothing
    @test c.magic == LK.LOCALE_MAGIC && gd.locale.refs[c.serial] === c
    # a locale that its blob still names is not freed by the stream
    LK.free_stream_locale(ld, LK.Ssetlocale(s, nothing))
    @test c.references[] == 1 && c.magic == LK.LOCALE_MAGIC &&
        gd.locale.refs[c.serial] === c
end

@testset "a stream counts a reference on its locale (Ssetlocale pl-stream.c:1953-1971, S__close :2323)" begin
    gd, ld = _b1_new()
    l, w = _b1_locale(gd, ld, "!")
    s = LK.Sopen_string(Vector{UInt8}(codeunits("s13b1b")), 6, "r")
    LK.Ssetlocale(s, LK._locale_snapshot(gd, l))
    @test l.references[] == 2
    LK.Ssetlocale(s, LK._locale_snapshot(gd, l))                    # the locale it has: nothing changes
    @test l.references[] == 2
    _b1_collect!(gd, ld)                                            # the blob goes, the locale stays with the stream
    @test !_b1_alive(ld, w, "locale") && l.references[] == 1 && l.symbol === nothing
    @test l.magic == LK.LOCALE_MAGIC && l.decimal_point == "!"
    t = LK.PL_new_term_ref(ld)
    @test LK.stream_locale_prop(ld, s, t)                           # and is found through it, with a new blob
    w2 = LK.blob_handle(LK.PL_get_atom(ld, t))
    @test _b1_alive(ld, w2, "locale") && l.references[] == 2 &&
        LK.blob_handle(l.symbol) == w2
    @test LK.Sclose(s) == 0
    @test l.references[] == 1 && s.locale === nothing
    _b1_drop!(ld, t)
    _b1_collect!(gd, ld)
    @test !_b1_alive(ld, w2, "locale") && l.references[] == 0 && l.magic == 0

    # another locale in its place: the first one's reference goes
    a, _ = _b1_locale(gd, ld, "a")
    b, _ = _b1_locale(gd, ld, "b")
    s = LK.Sopen_string(Vector{UInt8}(codeunits("s13b1b")), 6, "r")
    LK.Ssetlocale(s, LK._locale_snapshot(gd, a))
    LK.Ssetlocale(s, LK._locale_snapshot(gd, b))
    @test a.references[] == 1 && b.references[] == 2
    LK.Ssetlocale(s, nothing)
    @test b.references[] == 1
    # a locale with no object behind it is not counted
    LK.Ssetlocale(s, LK.PL_locale(".", nothing, nothing))
    @test LK.NO_LOCALE_REFERENCES[] == 0
    @test LK.Sclose(s) == 0
    @test LK.NO_LOCALE_REFERENCES[] == 0
end

@testset "a call collects while a second thread runs, as when there is none" begin
    gd, ld = _b1_program()
    n = gd.atoms.gc
    @test _b1_true(gd, ld, "alone")
    @test gd.atoms.gc == n + 1
    @test _b1_true(gd, ld, "beside")
    @test gd.atoms.gc == n + 2 && !(@atomic gd.atoms.gc_active)
    @test _b1_true(gd, ld, "alone")                                 # the thread has been joined
    @test gd.atoms.gc == n + 3
end
