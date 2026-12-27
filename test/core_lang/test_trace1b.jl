# ORIGINAL: LK-ONLY — TRACE1B: the tracer's `/` search (pl-trace.c find_data :71, canUnifyTermWithGoal :356, keep_searching :410, setupFind :624, target af9e2e7e). Expected values are hand-derived from the C: these are static functions of the tracer (its prompt reads a terminal and nothing here is reachable from Prolog), so swipl cannot be asked for them; each testset names the lines it follows. A search is made by `setupFind` from the command's text, and the goals it is tried against are frames of predicates made here.
# allow-new-artifact: TRACE1B, the test of find_data, canUnifyTermWithGoal, keep_searching and setupFind (pl-trace.c:66-82, 345-424, 624-700)
# test/core_lang/test_trace1b.jl — what TRACE1B added, checked on the code:
#   * `setupFind`: the port letters, the goal read from the rest of the text (a variable, an atom, a compound), the repeat of the last search, the three messages;
#   * `keep_searching`: no search, a search that is off, a port that is not wanted, the goal that ends the search;
#   * `canUnifyTermWithGoal`: the three search types, the functor test, the argument-by-argument unification that leaves the frame's arguments as they were.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# an engine with the frames of test_trace1a.jl's `_trhand`'s kind: a bare database, one foreign frame, the user_error stream readable by `_tbcap`
function _tbhand(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    z = LK.pushFrame!(ld, ld.lTop)
    ld.frames[z].predicate =
        LK.lookupProcedure(LK.mk_sym(T, :tb1bz), 0, LK.MODULE_user(gd)).definition
    ld.frames[z].parent = 0
    ld.frames[z].level = UInt32(0)
    ld.lTop = LK.argFrameP(ld.frames[z].base, 0)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# what `f()` writes to the stream slot `slot` (SNO_USER_ERROR), the slot restored afterwards
function _tbcap(f, ld, slot::Int)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    orig = ld.IO_streams[slot + 1]
    ld.IO_streams[slot + 1] = s
    try
        f()
    finally
        ld.IO_streams[slot + 1] = orig
    end
    LK.Sflush(s)
    b = bufp[]
    out = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

# a frame of the predicate `name/length(args)` in module user, its arguments the terms the texts read as (an atom, a compound, a variable)
function _tbframe!(ld, name::Symbol, args::Vector{String}, ::Type{T}) where {T}
    refs = Int[]
    LK.PL_open_foreign_frame(ld)                            # the handles are above the frame of the call before (pl-fli.c:240)
    for a in args
        t = LK.PL_new_term_ref(ld)
        @assert LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(a)), t)
        push!(refs, t)
    end
    pr = LK.lookupProcedure(LK.mk_sym(T, name), length(args), LK.MODULE_user(ld.GD))
    fr = LK.pushFrame!(ld, ld.lTop)
    ld.frames[fr].predicate = pr.definition
    ld.lTop = LK.argFrameP(ld.frames[fr].base, length(args))
    for (i, t) in enumerate(refs)
        ld.slots[LK.argFrameP(ld.frames[fr].base, i - 1) + 1] = ld.slots[t + 1]
    end
    return fr
end

# `setupFind(text)` with what it wrote to user_error: `(rc, text)`
function _tbfind(ld, text::String)
    rc = Ref(false)
    out = _tbcap(ld, LK.SNO_USER_ERROR) do
        rc[] = LK.setupFind(ld, text)
    end
    return rc[], out
end

_tbkey(::Type{T}, s::Symbol) where {T} = LK.sym_key(LK.mk_sym(T, s))

@testset "TRACE1B TRACE_FIND_* and a new find_data (pl-trace.c:66-82)" begin
    @test [LK.TRACE_FIND_NONE, LK.TRACE_FIND_ANY, LK.TRACE_FIND_NAME, LK.TRACE_FIND_TERM] ==
        [0, 1, 2, 3]
    f = LK.find_data{_TB}()
    @test f.port == 0 && !f.searching && f.type == LK.TRACE_FIND_NONE
    @test f.name === nothing && f.functor === nothing && f.term === nothing
    gd, ld = _tbhand(_TB)
    @test ld.trace_find === nothing                          # LD->trace.find is NULL in a new engine
end

@testset "TRACE1B setupFind: the messages and the repeat (pl-trace.c:632-657, 686)" begin
    gd, ld = _tbhand(_TB)
    # no specification and no search before (:633-636): the message, false, nothing is made
    for blank in ("", "   ", " \t ")
        rc, out = _tbfind(ld, blank)
        @test !rc && out == "[No previous search]\n"
        @test ld.trace_find === nothing
    end
    # a letter that is no port (:649): the message, false; `find` is not allocated before the ports are read
    rc, out = _tbfind(ld, "x foo")
    @test !rc && out == "[Illegal port specification]\n"
    @test ld.trace_find === nothing
    rc, out = _tbfind(ld, "cx foo")                          # the first letter is accepted, the second is not
    @test !rc && out == "[Illegal port specification]\n"
    @test ld.trace_find === nothing
    # a find_data with port 0 is no previous search (:633: `!LD->trace.find->port`)
    ld.trace_find = LK.find_data{_TB}()
    rc, out = _tbfind(ld, "")
    @test !rc && out == "[No previous search]\n"
    @test !ld.trace_find.searching
    # a search is made; the empty text then repeats it (:637-638): searching again, nothing else touched
    rc, out = _tbfind(ld, "cr foo")
    @test rc && out == ""
    f = ld.trace_find
    @test f.port == 9 && f.type == LK.TRACE_FIND_NAME && f.searching   # c = 1, r = 8
    f.searching = false
    rc, out = _tbfind(ld, "  ")
    @test rc && out == ""
    @test f.searching && f.port == 9 && f.type == LK.TRACE_FIND_NAME
    @test ld.trace_find === f
    # a goal that is neither a variable, an atom nor a compound (:686): the message, false, the search is left as it was
    f.searching = false
    nf = ld.nfliframes
    rc, out = _tbfind(ld, "e 42")
    @test !rc && out == "[Illegal goal specification]\n"
    @test !f.searching && f.port == 9 && f.type == LK.TRACE_FIND_NAME
    @test ld.nfliframes == nf                                # the foreign frame is discarded on the way out
    # a syntax error: false, no message, the search is left as it was (:667-670)
    rc, out = _tbfind(ld, "e foo(")
    @test !rc && out == ""
    @test !f.searching && f.port == 9
    @test ld.nfliframes == nf
end

@testset "TRACE1B setupFind: ports and goals (pl-trace.c:640-700)" begin
    gd, ld = _tbhand(_TB)
    # one letter each, :641-652: c CALL 0x1, e EXIT 0x2, f FAIL 0x4, r REDO 0x8, u UNIFY 0x10, a all five
    ports = Pair{String, Int}[
        "c" => 1,
        "e" => 2,
        "f" => 4,
        "r" => 8,
        "u" => 16,
        "a" => 31,
        "ef" => 6,
        "ur" => 24,
        "cc" => 1
    ]
    for (spec, want) in ports
        rc, out = _tbfind(ld, spec)
        @test rc && out == ""
        @test ld.trace_find.port == want
        @test ld.trace_find.searching
    end
    # no goal: the text `_` is read (:660-661), a variable: ANY
    rc, _ = _tbfind(ld, "c")
    f = ld.trace_find
    @test rc && f.type == LK.TRACE_FIND_ANY && f.port == 1 && f.searching
    f.searching = false
    rc, _ = _tbfind(ld, "c X")                               # a variable written out
    @test rc && f.type == LK.TRACE_FIND_ANY && f.searching
    # an atom: NAME, the name kept (:675)
    f.searching = false
    rc, _ = _tbfind(ld, "  c    foo")                        # blanks before the ports and between the ports and the goal are skipped
    @test rc && f.type == LK.TRACE_FIND_NAME && f.port == 1 && f.searching
    @test LK.sym_key(f.name) == _tbkey(_TB, :foo)
    # a compound: TERM, the functor (name, arity) and a record of the term (:677-680)
    f.searching = false
    rc, _ = _tbfind(ld, "a  foo(a, _)")                      # the goal is the whole rest of the text, blanks inside included
    @test rc && f.type == LK.TRACE_FIND_TERM && f.port == 31 && f.searching
    @test LK.sym_key(f.functor[1]) == _tbkey(_TB, :foo) && f.functor[2] == 2
    @test f.term !== nothing
    # the same find_data is used again (:663-664: allocated once)
    @test ld.trace_find === f
    nf = ld.nfliframes
    rc, _ = _tbfind(ld, "e bar")
    @test rc && f.type == LK.TRACE_FIND_NAME && f.port == 2
    @test ld.nfliframes == nf
end

@testset "TRACE1B keep_searching (pl-trace.c:410-424)" begin
    gd, ld = _tbhand(_TB)
    fr = _tbframe!(ld, :foo, ["a", "b"], _TB)
    CALL, EXIT, REDO = LK.CALL_PORT, LK.EXIT_PORT, LK.REDO_PORT
    # no search at all (:411): false, nothing is made
    @test !LK.keep_searching(ld, CALL, fr)
    @test ld.trace_find === nothing
    # a find_data that is not searching: false
    ld.trace_find = LK.find_data{_TB}()
    @test !LK.keep_searching(ld, CALL, fr)
    # searching, but the port is not one of the wanted (:424): keep going, still searching
    @test _tbfind(ld, "e")[1]
    f = ld.trace_find
    @test f.searching && f.port == EXIT
    @test LK.keep_searching(ld, CALL, fr)
    @test f.searching
    # the wanted port and any goal (:414-417): the search ends, false
    @test !LK.keep_searching(ld, EXIT, fr)
    @test !f.searching
    @test !LK.keep_searching(ld, EXIT, fr)                   # not searching any more
    # the port is a mask: c and r are wanted, an exit is not
    @test _tbfind(ld, "cr foo")[1]
    @test LK.keep_searching(ld, EXIT, fr) && f.searching
    @test !LK.keep_searching(ld, REDO, fr) && !f.searching
    # the goal does not match (:418): keep going, still searching
    @test _tbfind(ld, "c bar")[1]
    @test LK.keep_searching(ld, CALL, fr) && f.searching
    @test _tbfind(ld, "c foo(b, _)")[1]
    @test LK.keep_searching(ld, CALL, fr) && f.searching
    # the goal matches: Got you
    @test _tbfind(ld, "c foo")[1]
    @test !LK.keep_searching(ld, CALL, fr) && !f.searching
    @test _tbfind(ld, "c foo(a, _)")[1]
    @test !LK.keep_searching(ld, CALL, fr) && !f.searching
end

@testset "TRACE1B canUnifyTermWithGoal (pl-trace.c:356-398)" begin
    gd, ld = _tbhand(_TB)
    foo2 = _tbframe!(ld, :foo, ["a", "b"], _TB)
    foo0 = _tbframe!(ld, :foo, String[], _TB)
    foo3 = _tbframe!(ld, :foo, ["a", "b", "c"], _TB)
    bar2 = _tbframe!(ld, :bar, ["a", "b"], _TB)
    cmp = _tbframe!(ld, :foo, ["g(a)", "h(b, c)"], _TB)
    var = _tbframe!(ld, :foo, ["a", "_"], _TB)
    can(spec::String, fr::Int) =
        (@test _tbfind(ld, spec)[1]; LK.canUnifyTermWithGoal(ld, fr))
    nf = ld.nfliframes
    # ANY: every goal (:362-363)
    @test can("a", foo2) && can("a", foo0) && can("a", bar2)
    # NAME: the predicate's name, whatever its arity (:364-365)
    @test can("a foo", foo2) && can("a foo", foo0) && can("a foo", foo3)
    @test !can("a bar", foo2) && can("a bar", bar2)
    # TERM: the functor must be the same (:367), so another name or another arity is false (:396)
    @test can("a foo(a, b)", foo2)
    @test !can("a foo(a, b)", bar2)
    @test !can("a foo(a, b)", foo3)
    @test !can("a foo(a, b)", foo0)
    @test can("a foo(a, b, c)", foo3)
    # then every argument is tried (:383-391), the first and the last
    @test !can("a foo(x, b)", foo2)
    @test !can("a foo(a, x)", foo2)
    @test !can("a foo(b, a)", foo2)                          # the arguments are compared in their places
    @test can("a foo(_, b)", foo2) && can("a foo(a, _)", foo2) && can("a foo(_, _)", foo2)
    @test !can("a foo(a, b, x)", foo3)                       # the third of three
    # a compound argument unifies with a compound, a variable argument with anything
    @test can("a foo(g(a), h(b, c))", cmp)
    @test can("a foo(g(_), h(_, c))", cmp)
    @test can("a foo(_, _)", cmp)
    @test !can("a foo(g(b), h(b, c))", cmp)
    @test !can("a foo(h(a), h(b, c))", cmp)
    @test !can("a foo(a, h(b, c))", cmp)
    @test can("a foo(a, b)", var) && can("a foo(a, x)", var) # a variable argument of the frame unifies with `b` and with `x`
    # each argument is unified on its own and the bindings are undone (can_unify discards its foreign frame), so the variable shared by two
    # arguments of the search term does not link them: foo(g(X), X) against foo(g(a), b) is true (:383-391, pl-prims.c can_unify)
    fx = _tbframe!(ld, :foo, ["g(a)", "b"], _TB)
    @test can("a foo(g(X), X)", fx)
    # the frame's arguments are as they were: an unbound argument is still unbound
    @test LK.PL_is_variable(ld, LK.argFrameP(ld.frames[var].base, 1))
    @test ld.nfliframes == nf + 1                            # every foreign frame opened was discarded; the one is _tbframe!'s for `fx`
    # an unknown type is upstream's assert(0)
    ld.trace_find.type = 99
    @test_throws ErrorException LK.canUnifyTermWithGoal(ld, foo2)
    # no find_data: a TypeError
    ld.trace_find = nothing
    @test_throws TypeError LK.canUnifyTermWithGoal(ld, foo2)
end

# pl-trace.c setupFind: the record of the earlier TERM search is freed, so its atom references are given back (kills
# TRACE1B-52). Written from the C: swipl reaches the search only from the interactive tracer.
function _tbrefs(ld, s::Symbol)
    w = LK._atom_word!(ld, LK.mk_sym(_TB, s))
    rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return LK.ATOM_REF_COUNT(@atomic rec.references)
end

@testset "TRACE1B setupFind: the earlier TERM record is freed (pl-trace.c:668-669)" begin
    gd, ld = _tbhand(_TB)
    n = _tbrefs(ld, :tb52_atom)
    @test _tbfind(ld, "c foo(tb52_atom)")[1]
    @test _tbrefs(ld, :tb52_atom) == n + 1                   # the record holds the atom
    @test _tbfind(ld, "c bar")[1]
    @test _tbrefs(ld, :tb52_atom) == n
end
