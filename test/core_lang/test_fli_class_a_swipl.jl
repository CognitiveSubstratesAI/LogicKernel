# ORIGINAL: SURGE-S12's gate — PL_dispatch_hook, PL_call, PL_new_blob, _PL_unregister_keys, PL_warningX, PL_print_message, _PL_get_arg and the xpce references of pl-fli.c (src/pl-fli.jl); upstream has no such test.
# test/core_lang/test_fli_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_RDB` is generic over the term type).
#
# These are C-interface contracts that no Prolog goal reaches directly (an embedder's calls), so swipl 10.1.20 cannot be asked for their
# answers: the expected values are written from pl-fli.c at the pin 18168e62 (the line of each function is named at its testset) and from
# the Prolog the C calls (`callProlog`, pl-pro.c; `print_message/2`; pl-init.c `warning`). The messages are read through the
# `user:message_hook/3` collector of term_under_test.jl, as test_autoload_trap.jl reads `warning`'s.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-fli.jl, src/pl-global.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A database holding `clauses`, a foreign frame open, and `n` term references holding the values `vs` (value `i` is reference `t + i - 1`); `(db, t)`."
function _s12_engine(vs::Vector{_R}; clauses=Tuple{_R, Union{Nothing, _R}}[])
    db = _rdb(clauses)
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db, t
end

"The pending exception's ball, cleared; `nothing` when none is pending."
function _s12_ball(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return ball
end

@testset "PL_dispatch_hook: the hook installed is the one returned next (pl-fli.c:5666)" begin
    db = _RDB()
    gd = db.gd
    f1(x) = 0
    f2(x) = 1
    @test isempty(gd.foreign_dispatch_events)
    @test LK.PL_dispatch_hook(gd, nothing) === nothing           # NULL for NULL
    @test LK.PL_dispatch_hook(gd, f1) === nothing                # nothing installed before
    @test gd.foreign_dispatch_events == Function[f1]
    @test LK.PL_dispatch_hook(gd, f2) === f1                     # `old` is the hook it replaces
    @test gd.foreign_dispatch_events == Function[f2]
    @test LK.PL_dispatch_hook(gd, nothing) === f2                # NULL removes it
    @test isempty(gd.foreign_dispatch_events)
    @test LK.PL_dispatch_hook(gd, nothing) === nothing
    # a database is its own: another one made after the hook was installed holds none
    LK.PL_dispatch_hook(gd, f1)
    @test isempty(_RDB().gd.foreign_dispatch_events)
    @test LK.PL_dispatch_hook(gd, nothing) === f1
end

@testset "PL_call: the goal is called once, its bindings kept, an exception left pending (pl-fli.c:4825)" begin
    # hand-written: `PL_call` is `callProlog(m, t, PL_Q_PASS_EXCEPTION, NULL)`; the goals are plain predicates of `user`
    clauses = Tuple{_R, Union{Nothing, _R}}[
        (_rf("p", _rs(:a)), nothing),
        (_rf("p", _rs(:b)), nothing),
        (_rs(:q), _rs(:fail)),
        (_rs(:r), _rf("throw", _rs(:boom)))
    ]
    db, t = _s12_engine(
        _R[
            _rf("p", _rv(1)),                                    # t: p(X), two solutions
            _rs(:q),                                             # t + 1: fails
            _rs(:r),                                             # t + 2: throws boom
            _rf(":", _rs(:user), _rf("p", _rs(:b))),             # t + 3: a qualified goal
            _rg(Int64(1)),                                       # t + 4: not callable
            _rf("p", _rs(:c))                                    # t + 5: no solution
        ]; clauses
    )
    ld = db.ld
    # the first solution only, and its binding stays
    @test LK.PL_call(ld, t, 0)
    ans = lk_answer(ld, t)
    @test lk_name(child(ans, 1)) == :p
    @test lk_name(child(ans, 2)) == :a
    @test ld.exception_term == 0
    # a goal that fails: false, nothing pending
    @test !LK.PL_call(ld, t + 1, 0)
    @test ld.exception_term == 0
    # a goal that throws: false, the ball pending (PL_Q_PASS_EXCEPTION)
    @test !LK.PL_call(ld, t + 2, 0)
    @test ld.exception_term != 0
    ball = _s12_ball(ld)
    @test lk_name(ball) == :boom
    @test ld.exception_term == 0
    # the module qualifier is stripped (`PL_strip_module`)
    @test LK.PL_call(ld, t + 3, 0)
    @test !LK.PL_call(ld, t + 5, 0)
    @test ld.exception_term == 0
    # an integer is no goal: type_error(callable, 1), pending
    @test !LK.PL_call(ld, t + 4, 0)
    ball = _s12_ball(ld)
    @test ball !== nothing
    @test lk_name(child(ball, 1)) == :error
    formal = child(ball, 2)
    @test lk_name(child(formal, 1)) == :type_error
    @test lk_name(child(formal, 2)) == :callable
    @test lk_value(child(formal, 3)) == 1
end

@testset "PL_new_blob: the atom of a blob's bytes, one per content for a unique type (pl-fli.c:726)" begin
    # hand-written: only C reaches `PL_new_blob`; the contract is `lookupBlob`'s (pl-atom.c) through `initAtoms`
    gd = _RDB().gd
    uniq = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "s12_unique")
    plain = LK.PL_blob_t(UInt32(0), "s12_plain")
    a1 = LK.PL_new_blob(gd, UInt8[1, 2, 3], 3, uniq)
    @test a1 isa UInt64
    @test LK.isAtomW(a1)
    @test LK.PL_new_blob(gd, UInt8[1, 2, 3], 3, uniq) == a1            # the same bytes, the same atom
    @test LK.PL_new_blob(gd, UInt8[1, 2, 4], 3, uniq) != a1            # other bytes, another atom
    @test LK.PL_new_blob(gd, UInt8[1, 2, 9], 2, uniq) == LK.PL_new_blob(gd, UInt8[1, 2, 7], 2, uniq)   # `len` bytes only
    @test LK.PL_new_blob(gd, UInt8[1, 2, 3], 3, uniq) != LK.PL_new_blob(gd, UInt8[1, 2, 3], 2, uniq)   # ... and its length counts
    # a type that is not unique makes a new atom for every call
    b1 = LK.PL_new_blob(gd, UInt8[7, 7], 2, plain)
    b2 = LK.PL_new_blob(gd, UInt8[7, 7], 2, plain)
    @test b1 != b2
    # the text type keeps its text
    t1 = LK.PL_new_blob(gd, Vector{UInt8}(codeunits("s12txt")), 6, LK.text_atom)
    @test t1 == LK.PL_new_blob(gd, Vector{UInt8}(codeunits("s12txt")), 6, LK.text_atom)
end

@testset "_PL_unregister_keys: the atoms among the keys are unregistered, nothing else changes (pl-fli.c:4525)" begin
    # hand-written: there is no atom GC here, so the call changes nothing; the keys it walks are `len`, not the whole vector
    gd = _RDB().gd
    uniq = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "s12_keys")
    a = LK.PL_new_blob(gd, UInt8[5], 1, uniq)
    keys = UInt64[a, UInt64(0), a]
    @test LK._PL_unregister_keys(3, keys) === nothing
    @test keys == UInt64[a, UInt64(0), a]
    @test LK._PL_unregister_keys(0, keys) === nothing
    @test LK._PL_unregister_keys(0, UInt64[]) === nothing
end

@testset "_PL_get_arg: argument i of a compound into a reference (pl-fli.c:2626)" begin
    db, t = _s12_engine(_R[_rf("f", _rs(:x), _rs(:y), _rg(Int64(3)))])
    ld = db.ld
    a = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, t, a)
    @test lk_name(lk_answer(ld, a)) == :x
    @test LK._PL_get_arg(ld, 2, t, a)
    @test lk_name(lk_answer(ld, a)) == :y
    @test LK._PL_get_arg(ld, 3, t, a)
    @test lk_value(lk_answer(ld, a)) == 3
end

@testset "the xpce references @(Integer) and @(Atom) (pl-fli.c:2777, 3371, 3390)" begin
    db, t = _s12_engine(_R[_rv(1), _rv(2), _rv(3)])
    ld = db.ld
    # _PL_put_xpce_reference_i: @(Integer)
    @test LK._PL_put_xpce_reference_i(ld, t, 42)
    x = lk_answer(ld, t)
    @test lk_name(child(x, 1)) == Symbol("@")
    @test nchildren(x) == 2
    @test lk_value(child(x, 2)) == 42
    # _PL_put_xpce_reference_a: @(Name)
    @test LK._PL_put_xpce_reference_a(ld, t + 1, _rs(:button))
    x = lk_answer(ld, t + 1)
    @test lk_name(child(x, 1)) == Symbol("@")
    @test nchildren(x) == 2
    @test lk_name(child(x, 2)) == :button
    # _PL_get_xpce_reference reads both back
    ref = LK.xpceref_t{_R}()
    @test LK._PL_get_xpce_reference(ld, t, ref)
    @test ref.type == LK.PL_INTEGER
    @test ref.i == 42
    ref = LK.xpceref_t{_R}()
    @test LK._PL_get_xpce_reference(ld, t + 1, ref)
    @test ref.type == LK.PL_ATOM
    @test lk_name(ref.a) == :button
    # a negative and a zero integer are integers
    @test LK._PL_put_xpce_reference_i(ld, t + 2, -7)
    ref = LK.xpceref_t{_R}()
    @test LK._PL_get_xpce_reference(ld, t + 2, ref)
    @test (ref.type, ref.i) == (LK.PL_INTEGER, -7)
end

@testset "_PL_get_xpce_reference: a term that is no @/1 is false; an @/1 of any other argument is true and leaves ref (pl-fli.c:2777)" begin
    db, t = _s12_engine(
        _R[
            _rf("f", _rg(Int64(1))),                             # t: not @/1
            _rs(:a),                                             # t + 1: an atom
            _rf("@", _rv(1)),                                    # t + 2: @(Var)
            _rf("@", _rg(2.5)),                                  # t + 3: @(Float)
            _rf("@", _rg("s")),                                  # t + 4: @(String)
            _rf("@", _rs(:a), _rs(:b)),                          # t + 5: @/2
            _rv(2)                                               # t + 6: a variable
        ]
    )
    ld = db.ld
    fresh() = LK.xpceref_t{_R}()
    for k in (0, 1, 5, 6)
        ref = fresh()
        @test !LK._PL_get_xpce_reference(ld, t + k, ref)         # !isTerm(w), or another functor
        @test (ref.type, ref.i, ref.a) == (0, 0, nothing)
    end
    # hand-written, the mechanical result of the C: the loop falls out to the C's final return, which answers true; `ref` is not written
    for k in (2, 3, 4)
        ref = fresh()
        @test LK._PL_get_xpce_reference(ld, t + k, ref)
        @test (ref.type, ref.i, ref.a) == (0, 0, nothing)
    end
end

@testset "PL_warningX: the text through warning/1's message, false (pl-fli.c:5897)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    LK.PL_open_foreign_frame(ld)
    lk_install_message_collector!(gd, ld; kinds=(:error,))
    lk_take_messages!(ld)
    # hand-written from pl-init.c `vwarning` (the same expectation as test_autoload_trap.jl's `warning` rows): one line per `\n`-separated text
    @test !LK.PL_warningX(gd, ld, "a\nb")
    msgs = Tuple{Symbol, String}[(k, _rcanonical(m)) for (k, m) in lk_take_messages!(ld)]
    @test msgs == [(:error, "message_lines([\"a\",\"b\"])")]
    @test !LK.PL_warningX(gd, ld, "single")
    msgs = Tuple{Symbol, String}[(k, _rcanonical(m)) for (k, m) in lk_take_messages!(ld)]
    @test msgs == [(:error, "message_lines([\"single\"])")]
end

@testset "PL_print_message: the message term with its severity through print_message/2 (pl-fli.c:5918)" begin
    db, t = _s12_engine(_R[_rf("s12_msg", _rg(Int64(1)))])
    gd, ld = db.gd, db.ld
    lk_install_message_collector!(gd, ld; kinds=(:error, :warning))
    lk_take_messages!(ld)
    @test LK.PL_print_message(ld, _rs(:error), t)
    msgs = Tuple{Symbol, String}[(k, _rcanonical(m)) for (k, m) in lk_take_messages!(ld)]
    @test msgs == [(:error, "s12_msg(1)")]
    @test LK.PL_print_message(ld, _rs(:warning), t)
    msgs = Tuple{Symbol, String}[(k, _rcanonical(m)) for (k, m) in lk_take_messages!(ld)]
    @test msgs == [(:warning, "s12_msg(1)")]
end
