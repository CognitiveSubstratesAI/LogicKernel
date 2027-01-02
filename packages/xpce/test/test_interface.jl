# ORIGINAL: the Prolog side of xpce (packages/xpce/swipl/interface.jl) with the kernel around it. swipl cannot answer for a program without
# a display, so the expected values are read from swipl/interface.c, whose lines are named. The foreign predicates are called as functions:
# the kernel does not include XPCE yet, so src/pl-ext.jl has no rows for them.
#
# NOT RUN when written (edit-only). One term type a process: LOGICKERNEL_TERM=alt chooses another.
using Test, LogicKernel

const LK = LogicKernel
const _R_PAYLOAD = Union{Int64, Float64, String, BigInt, Rational{BigInt}}
const KERNEL_TESTS = joinpath(@__DIR__, "..", "..", "..", "test")
include(joinpath(KERNEL_TESTS, "term_under_test.jl"))
include(joinpath(KERNEL_TESTS, "core_lang", "rules_common.jl"))

isdefined(LK, :XPCE) || Base.include(LK, joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = LK.XPCE
const S = X.S_pl2xpce

const DB = _rdb(Tuple{_R, Union{Nothing, _R}}[])
const gd = DB.gd
const ld = DB.ld
LK.TLD_set_LD(ld)                               # xpce calls the host without an engine: GLOBAL_LD()
LK.PL_open_foreign_frame(ld)

# ── terms ────────────────────────────────────────────────────────────

fresh() = LK.PL_new_term_ref(ld)
"A new reference to the term `text` reads as."
function term(text::String)
    t = fresh()
    LK.PL_put_term_from_chars(ld, t, UInt32(LK.REP_UTF8), -1, codeunits(text)) ||
        error("no term: $text")
    return t
end
function arg(t, i)
    t == 0 && return 0
    a = fresh()
    LK._PL_get_arg(ld, i, t, a)
    return a
end
"The term of `text`, in which `P` stands for what `p` references."
function with(p, text::String)
    t = term("t(P, ($text))")
    LK.PL_unify(ld, arg(t, 1), p) || error("P is bound")
    return arg(t, 2)
end
"`t == text`; no term (0, `raised` without an exception) is equal to nothing: the kernel ends the process on it."
same(t, text::String) = t != 0 && LK.PL_compare(ld, t, term(text)) == 0
same(t, u::Int) = t != 0 && u != 0 && LK.PL_compare(ld, t, u) == 0
"Does `t` unify with the term `u`? Nothing stays bound."
function fits(t, u::Int)
    t == 0 && return false
    fid = LK.PL_open_foreign_frame(ld)
    ok = LK.PL_unify(ld, t, u)
    LK.PL_discard_foreign_frame(ld, fid)
    return ok
end
fits(t, text::String) = fits(t, term(text))
"The value of `f()` and a reference to the exception it left, which is taken away (0: none)."
function raised(f)
    LK.PL_clear_exception(ld)
    r = f()
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return (r, 0)
    t = fresh()
    LK.PL_put_term(ld, t, ex)
    LK.PL_clear_exception(ld)
    return (r, t)
end
prove(text::String) = LK.PL_call(gd, ld, term(text), DB.user.index)

# ── objects ──────────────────────────────────────────────────────────

int(i) = X.toInt(Int(i))
name(s) = X.CtoName(s)
"A reference to the new object `text` describes."
function object(text::String)
    p = fresh()
    r, ex = raised(() -> X.pl_new(ld, p, term(text)))
    r && ex == 0 || error("no object: $text")
    return p
end
"The object the term `t` denotes."
denoted(t) = X.termToObject(ld, t, nothing, nothing, false)
denoted(text::String) = denoted(term(text))
"What `get(P, Message, V)` leaves in `V`; 0 if it fails."
function got(p, message::String)
    v = fresh()
    return X.pl_get(ld, p, term(message), v) ? v : 0
end
"The term `put_object` makes of `obj` (C: the pointer is cast to PceObject by the call)."
function put(obj)
    t = fresh()
    @test X.put_object(ld, t, convert(X.PceAny, obj))
    return t
end
"What `f()` writes on user_output, a stream into memory while it runs."
function printed(f)
    buffer = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    size = Ref(0)
    old = ld.IO_streams[LK.SNO_USER_OUTPUT + 1]
    s = LK.Sopenmem(ld, buffer, size, "w")
    ld.IO_streams[LK.SNO_USER_OUTPUT + 1] = s
    try
        f()
        LK.Sflush(s)
        return buffer[] === nothing ? "" : String(copy(buffer[][1:size[]]))
    finally
        ld.IO_streams[LK.SNO_USER_OUTPUT + 1] = old
        LK.Sclose(s)
    end
end

@testset "pce_init/3 (C 4194-4262)" begin
    @test !S.initialised
    # unbound arguments: no home, no directories
    @test raised(() -> X.pl_pce_init(ld, fresh(), fresh(), fresh())) == (true, 0)
    @test S.initialised
    constants = S.constants
    @test constants isa X.prolog_constants{_R}
    @test raised(() -> X.pl_pce_init(ld, fresh(), fresh(), fresh())) == (true, 0)
    @test S.constants === constants                                 # once
    @test X.pceObjectFromName(name("prolog")) == S.PROLOG           # ->name_reference: prolog
    @test S.char_array_type === nothing                             # made at its first use (5)
end
@testset "install_pl2xpce (C 638-683): no predicate without the system libraries" begin
    # DIVERGES (pinned here): upstream's shared object does not open without them. With all of them the predicates are registered, which needs xpce in the
    # kernel's table of foreign functions (src/pl-ext.jl).
    missing_ = [
        l for l in (X.libSDL3, X.libSDL3_image, X.libcairo, X.libpango, X.libpangocairo) if
        LK.PL_dlopen(l, LK.RTLD_NOW) == C_NULL
    ]
    if isempty(missing_)
        @test raised(() -> X.pl2xpce_libraries(ld)) == (true, 0)
    else
        _, ex = raised(() -> X.install_pl2xpce(gd, ld, DB.user))
        @test !S.pce_initialised
        @test fits(ex, "error(shared_object(open, _), _)")
        msg = LK.PL_get_nchars(ld, arg(arg(ex, 1), 2), UInt32(LK.CVT_ATOM))
        @test msg !== nothing && startswith(
            String(copy(msg[2])), "library(pce) needs the system library $(missing_[1]): "
        )
    end
end
LK.PL_register_blob_type(ld.atoms, X.pce_blob)                      # install_pl2xpce() does it, C 648

@testset "object to term: put_object (C 3179-3220)" begin
    @test same(put(int(42)), "42")
    @test same(put(int(-7)), "-7")
    @test same(put(X.toNum(1.5)), "1.5")
    @test same(put(name("a b")), "'a b'")
    @test same(put(X.instance(X.GD.PCE)), "@(pce)")
    @test same(put(X.NIL), "@(nil)")
    @test same(put(X.DEFAULT), "@(default)")
    @test same(put(X.ON), "@(on)")
    p = object("point(1,2)")
    o = denoted(p)
    @test same(put(o), p) && fits(put(o), p)                        # one blob an object: ==/2 asks the type's compare hook, unification the atom
    @test LK.PL_get_atom(ld, put(o)) == LK.PL_get_atom(ld, p)
    @test LK.PL_is_variable(ld, p) == false && X.is_pce_blob(ld, p, Ref{X.PceAny}(nothing))
    # a prolog_term is the term itself
    h = X.makeTermHandle(ld, term("f(x, [y])"))
    @test same(put(h), "f(x, [y])")
    # the handle of a method written in Prolog is an object reference (xpce 31285e1e0)
    m = fresh()
    @test X.pl_pce_method_implementation(ld, term("some_id"), m)
    @test same(put(denoted(m)), m)
end

@testset "term to object: termToObject (C 1727-1905)" begin
    @test denoted("hello") == X.instance(name("hello"))
    @test denoted("42") == int(42)
    @test X.valNum(denoted("2.5")) == 2.5
    @test denoted("@(nil)") == X.NIL
    @test denoted("@(pce)") == X.instance(X.GD.PCE)

    s = denoted("\"a string\"")                                     # C 1882
    @test X.instanceOfObject(s, X.GD.ClassString) && X.strName(s) == "a string"
    s = denoted("string(hello)")                                    # C 1786
    @test X.instanceOfObject(s, X.GD.ClassString) && X.strName(s) == "hello"
    s = denoted("string(12)")                                       # CVT_ALL: numbers too
    @test X.strName(s) == "12"
    @test S.char_array_type === nothing
    s = denoted("string(string(inner))")                            # no Prolog text: by type char_array
    @test X.strName(s) == "inner"
    @test S.char_array_type !== nothing

    p = X.Point(denoted("point(3, 4)"))                             # Class(Args ...)
    @test (X.valInt(p.x), X.valInt(p.y)) == (3, 4)
    @test X.instanceOfObject(denoted("new(chain)"), X.GD.ClassChain)
    v = fresh()
    LK.PL_put_term(ld, v, term("new(N, point(5, 6))"))              # new(B, box): binds N
    o = denoted(v)
    @test same(arg(v, 1), put(o))

    @test denoted("prolog(12)") == int(12)                          # numbers as xpce has them, C 1822
    h = denoted("prolog(f(x))")
    @test X.pceInstanceOf(h, S.ClassProlog) != 0
    @test same(X.getTermHandle(ld, h), "f(x)")
end

@testset "lists become a code_vector, a chain or a vector (C 1675-1690, 1836-1850, 1897)" begin
    @test X.type2vectorClassName(nothing) == X.NAME_codeVector
    @test X.type2vectorClassName(X.cToPceType("chain")) == X.NAME_chain
    @test X.type2vectorClassName(X.cToPceType("vector")) == X.NAME_vector
    @test X.type2vectorClassName(X.cToPceType("int")) == X.NAME_codeVector

    v = denoted("[a, 2]")
    @test X.instanceOfObject(v, X.GD.ClassCodeVector) && X.valInt(X.PceVector(v).size) == 2
    long = "[" * join(1:40, ",") * "]"                              # more than LIST_OBJECTS_LOCAL
    v = X.PceVector(denoted(long))
    @test X.valInt(v.size) == 40 && v.elements[40] == int(40)
    chain = X.cToPceType("chain")
    c = X.termToObject(ld, term("[a, b, c]"), chain, nothing, false)
    @test X.instanceOfObject(c, X.GD.ClassChain) && X.valInt(X.Chain(c).size) == 3
    c = X.termToObject(ld, term("[]"), chain, nothing, false)
    @test X.instanceOfObject(c, X.GD.ClassChain) && X.valInt(X.Chain(c).size) == 0
    r, ex = raised(() -> denoted("[a|b]"))                          # CVT_EXCEPTION
    @test r === nothing && fits(ex, "error(type_error(list, _), _)")
end

@testset "terms that denote no object (C 770-965, 1161-1185, 1905)" begin
    for (text, ball) in (
        ("@(s13x40_none)", "existence_error(pce(object), @(s13x40_none))"),
        ("@(12)", "type_error(pce(object), @(12))"),                # @Integer is no reference
        ("_", "instantiation_error")
    )
        r, ex = raised(() -> denoted(text))
        @test r === nothing
        @test same(arg(ex, 1), ball)
    end
    # EX_BAD_INTEGER_OBJECT_REF (C 813): no function of the file raises it
    r, ex = raised(() -> X.ThrowException(ld, X.EX_BAD_INTEGER_OBJECT_REF, 0))
    @test r === false && same(arg(ex, 1), "existence_error(pce(object), @(0))")
    # new/2 wants an object, C 1870 and 1892
    for n in ("3", "3.5")
        # asked for an object first: pl_new() of a value that is no object ends the process
        o, ex = raised(() -> X.termToObject(ld, term(n), nothing, nothing, true))
        @test o === nothing && same(arg(ex, 1), "type_error(pce(object), $n)")
        o === nothing || continue
        r, ex = raised(() -> X.pl_new(ld, fresh(), term(n)))
        @test r === false && same(arg(ex, 1), "type_error(pce(object), $n)")
    end
    # new(Ref, _): a variable or @Name, C 1246-1285
    for ref in ("foo", "@(12)")
        r, ex = raised(() -> X.pl_new(ld, term(ref), term("point(1, 2)")))
        @test r === false && same(arg(ex, 1), "type_error(pce(named_reference), $ref)")
    end
end

@testset "named objects (C 1194-1240, 2507-2535)" begin
    @test !X.pl_object1(ld, term("@(s13x40_point)"))
    @test raised(() -> X.pl_new(ld, term("@(s13x40_point)"), term("point(1, 2)"))) ==
        (true, 0)
    @test X.pl_object1(ld, term("@(s13x40_point)"))
    @test same(got(term("@(s13x40_point)"), "y"), "2")
    @test same(put(denoted("@(s13x40_point)")), "@(s13x40_point)")
    t = term("@(N)")
    @test X.unifyReferenceArg(ld, arg(t, 1), denoted("@(s13x40_point)"))
    @test same(t, "@(s13x40_point)")
    # an anonymous object has no name to bind N to
    @test !X.unifyReferenceArg(ld, fresh(), denoted(object("point(1, 2)")))
    @test !X.pl_object1(ld, term("@(12)"))
    @test !X.pl_object1(ld, term("point(1, 2)"))
    # '$pce_object_blob'/2 gives the blob of a named object too, C 2573
    b = fresh()
    @test X.pl_pce_object_blob(ld, term("@(s13x40_point)"), b)
    @test X.is_pce_blob(ld, b, Ref{X.PceAny}(nothing))
    @test denoted(b) == denoted("@(s13x40_point)")
end

@testset "object/2: the description (C 1912-2040, 2921)" begin
    p = object("point(3, 4)")
    d = fresh()
    @test X.pl_object2(ld, p, d) && same(d, "point(3, 4)")
    t = term("point(A, 4)")
    @test X.pl_object2(ld, p, t) && same(t, "point(3, 4)")
    @test !X.pl_object2(ld, p, term("point(3, 5)"))
    @test !X.pl_object2(ld, p, term("size(_, _)"))
    @test !X.pl_object2(ld, p, term("point(_)"))
    @test !X.pl_object2(ld, p, term("12"))
    s = object("string(hello)")
    d = fresh()
    @test X.pl_object2(ld, s, d) && same(d, "string(hello)")
end

@testset "send/2 and get/3 on methods of xpce (C 2239-2470)" begin
    p = object("point(10, 20)")
    @test same(got(p, "x"), "10")
    @test X.pl_send(ld, p, term("x(15)"))
    @test same(got(p, "x"), "15")
    @test X.pl_send(ld, p, term("user:x(16)"))                      # the module is stripped
    @test same(got(p, "x"), "16")
    @test X.pl_get(ld, p, term("x"), term("16"))
    @test !X.pl_get(ld, p, term("x"), term("17"))
    @test X.pl_send(ld, p, term("set(1, 2)"))
    @test X.pl_send(ld, p, term("set(:=(y, 9))"))                   # Name := Value, C 2217
    @test same(got(p, "x"), "1") && same(got(p, "y"), "9")
    # the answer may be described by its functor: get(R, S, size(W, H)) is unifyObject()'s last part
    q = got(p, "copy")
    d = fresh()
    @test X.pl_object2(ld, q, d) && same(d, "point(1, 9)")
    # send_class/3, get_class/4
    @test X.pl_send_class(ld, p, term("point"), term("x(3)"))
    v = fresh()
    @test X.pl_get_class(ld, p, term("point"), term("x"), v) && same(v, "3")
    r, ex = raised(() -> X.pl_send_class(ld, p, term("s13x40_no_class"), term("x(3)")))
    @test r === false && same(arg(ex, 1), "existence_error(pce(class), s13x40_no_class)")
    @test X.TheThreadData().current_goal === nothing                # every goal was taken back
end

"error(Id)->feedback: only `throw` gives the error to the goal of the host (object.c:2828-2840)."
feedback(id, how) = (X.getConvertError(X.GD.ClassError, name(id)).feedback = name(how))

@testset "errors with feedback backtrace, xpce's default: a message, no exception" begin
    # error.c:408, 410, 490: argument_type, missing_argument and no_behaviour are EF_BACKTRACE|ET_WARNING, so errorObjectv() does not put
    # them into the goal (object.c:2828) and displayError() writes them (error.c:97-124): the call fails without a Prolog exception.
    # Read from C, not compared with a live swipl+xpce.
    p = object("point(10, 20)")
    debugging = X.GD.PCE.debugging
    for (call, id, text) in (
        (
            () -> X.pl_send(ld, p, term("s13x40_none(1)")),
            "no_behaviour",
            r"No implementation for: ->s13x40_none\n"
        ),
        (
            () -> X.pl_get(ld, p, term("s13x40_none"), fresh()),
            "no_behaviour",
            r"No implementation for: <-s13x40_none\n"
        ),
        (
            () -> X.pl_send(ld, p, term("x(hello)")),
            "argument_type",
            r"Argument 1 \(.*\): `.*' expected, found `hello'\n"
        )
    )
        result = Ref{Any}(nothing)
        written = printed(() -> (result[] = raised(call)))
        @test result[] == (false, 0)
        @test startswith(written, "[PCE warning: ") && endswith(written, "]\n") &&
            occursin(text, written)
        @test X.GD.PCE.last_error == name(id)
        @test X.GD.PCE.debugging == X.ON                            # error.c:121
        X.debuggingPce(X.GD.PCE, debugging)
    end
    @test same(got(p, "x"), "10")
    @test X.TheThreadData().current_goal === nothing                # every goal was taken back
end
foreach(id -> feedback(id, "throw"), ("no_behaviour", "argument_type", "missing_argument"))      # from here on the host gets them

@testset "errors of xpce as Prolog exceptions: EX_GOAL (C 780-815, 2440)" begin
    p = object("point(10, 20)")
    r, ex = raised(() -> X.pl_send(ld, p, term("s13x40_none(1)")))
    @test r === false
    @test same(
        ex,
        with(
            p, "error(pce(no_behaviour, [P, '->', s13x40_none]), send(P, s13x40_none(1)))"
        )
    )
    r, ex = raised(() -> X.pl_get(ld, p, term("s13x40_none"), fresh()))
    @test r === false
    @test same(
        ex, with(p, "error(pce(no_behaviour, [P, '<-', s13x40_none]), get(P, s13x40_none))")
    )
    # the implementation, the place of the argument, its name, the type and the value
    r, ex = raised(() -> X.pl_send(ld, p, term("x(hello)")))
    @test r === false
    @test fits(
        ex, with(p, "error(pce(argument_type, [_, 1, _, _, hello]), send(P, x(hello)))")
    )
    @test same(got(p, "x"), "10")
    # new/2: the context is new(Descr)
    r, ex = raised(() -> X.pl_new(ld, fresh(), term("point(hello, 1)")))
    @test r === false && fits(ex, "error(pce(argument_type, _), new(point(hello, 1)))")
    @test X.TheThreadData().current_goal === nothing                # every goal was taken back
end

@testset "freed objects (C 1044-1065, 1140-1155, 2543-2570)" begin
    p = object("point(1, 2)")
    writes(t) = begin
        buffer = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        size = Ref(0)
        s = LK.Sopenmem(ld, buffer, size, "w")
        LK.PL_write_term(gd, ld, s, t, 1200, 0)
        LK.Sflush(s)
        text = String(copy(buffer[][1:size[]]))
        LK.Sclose(s)
        text
    end
    @test occursin(r"^<pce>\(0x[0-9a-f]+,point\)$", writes(p))
    @test LK.PL_blob_data(ld.atoms, LK._atom_word!(ld, LK.PL_get_atom(ld, p)))[2] == 8        # DIVERGES 8: C has the size of the object
    @test X.pl_object1(ld, p)
    @test X.pl_send(ld, p, term("free"))                            # by xpce itself: the blob is still there
    @test !X.pl_object1(ld, p)
    @test writes(p) == "<pce>(freed)"
    r, ex = raised(() -> X.pl_get(ld, p, term("x"), fresh()))
    @test r === false && same(arg(ex, 1), with(p, "existence_error(pce(object), P)"))

    q = object("point(1, 2)")
    @test X.pl_pce_free(ld, q)
    @test !X.pl_object1(ld, q)
    @test X.pl_pce_free(ld, q)                                      # already released
    @test raised(() -> X.pl_pce_free(ld, term("@(s13x40_none)"))) == (true, 0)  # nothing to free
end

@testset "'\$chain_list'/2 (C 2617)" begin
    c = object("chain(a, 2, point(1, 1))")
    l = fresh()
    @test X.pl_chain_list(ld, c, l)
    @test fits(l, "[a, 2, _]") && !fits(l, "[a, 2]")
    @test !fits(l, "[a, 2, _, _|_]")                                # the list is closed
    # a named object got into a variable is @Name, not a blob (C 1012-1030)
    @test same(got(object("chain(@(nil))"), "head"), "@(nil)")
    @test X.pl_chain_list(ld, object("chain"), term("[]"))
    @test !X.pl_chain_list(ld, c, term("[a, 2]"))
    @test !X.pl_chain_list(ld, c, term("[b|_]"))
    @test raised(() -> X.pl_chain_list(ld, object("point(1, 1)"), fresh())) == (false, 0)   # no chain: fails
end

@testset "'\$member_chain'/2 on a snapshot (C 2863; DIVERGES: kept by number)" begin
    call(control, context, e, c) =
        X.pl_member_chain(ld, e, c, LK.control_t{_R}(control, UInt(context), nothing))
    c = object("chain(a, b, c)")
    e = fresh()
    r = call(LK.FRG_FIRST_CALL, 0, e, c)
    @test same(e, "a")
    @test r == LK.PL_retry_address(S.last_snapshot) &&
        collect(keys(S.snapshots)) == [S.last_snapshot]
    @test X.pl_send(ld, c, term("clear"))                           # does not change the enumeration
    e = fresh()
    @test call(LK.FRG_REDO, r, e, c) == r && same(e, "b")
    e = fresh()
    @test call(LK.FRG_REDO, r, e, c) == LK.FTRUE && same(e, "c")    # the last: no choice is left
    @test isempty(S.snapshots)

    c = object("chain(a, b, c)")
    @test call(LK.FRG_FIRST_CALL, 0, term("b"), c) != LK.FFALSE     # found in one call
    r = LK.PL_retry_address(S.last_snapshot)
    @test length(S.snapshots) == 1
    @test call(LK.FRG_CUTTED, r, 0, 0) == LK.FTRUE
    @test isempty(S.snapshots)
    @test call(LK.FRG_FIRST_CALL, 0, term("z"), c) == LK.FFALSE
    @test call(LK.FRG_FIRST_CALL, 0, fresh(), object("chain")) == LK.FFALSE
    @test call(LK.FRG_FIRST_CALL, 0, fresh(), object("point(1, 1)")) == LK.FFALSE
    @test isempty(S.snapshots)

    c = object("chain(point(1, 1), point(2, 2), last)")             # elements freed before they are reached
    l = fresh()
    @test X.pl_chain_list(ld, c, l)
    e = fresh()
    r = call(LK.FRG_FIRST_CALL, 0, e, c)
    @test X.pl_pce_free(ld, arg(arg(l, 2), 1))
    e = fresh()
    @test call(LK.FRG_REDO, r, e, c) == LK.FTRUE && same(e, "last")
end

@testset "methods written in Prolog (C 2146-2210, 2270-2420, 3231-3280)" begin
    @test prove(
        "assertz(pce_principal:(send_implementation(s13x40_m1, M, O) :- assertz(user:sent(M, O))))"
    )
    @test prove(
        "assertz(pce_principal:(get_implementation(s13x40_m2, triple(N), _, V) :- V is 3*N))"
    )
    @test prove(
        "assertz(pce_principal:(send_implementation(s13x40_m3, _, _) :- throw(ball)))"
    )
    # a class names itself @<name>_class (ker/class.c:153), so with another name new/2 cannot unify its reference and fails
    @test raised(
        () -> X.pl_new(ld, term("@(s13x40_other)"), term("class(s13x40_thing0, point)"))
    ) == (false, 0)
    class = object("new(@(s13x40_thing_class), class(s13x40_thing, point))")
    function method(kind, id, description)
        h = fresh()
        @test X.pl_pce_method_implementation(ld, term(id), h)
        t = term("t(H, $description)")
        LK.PL_unify(ld, arg(t, 1), h) || error("H is bound")
        m = fresh()
        @test raised(() -> X.pl_new(ld, m, arg(t, 2))) == (true, 0)
        @test X.pl_send(ld, class, with(m, "$kind(P)"))
    end
    method("send_method", "s13x40_m1", "send_method(note, vector(int, prolog, name), H)")
    method("get_method", "s13x40_m2", "get_method(triple, int, vector(int), H)")
    method("send_method", "s13x40_m3", "send_method(fails, new(vector), H)")
    p = object("s13x40_thing(1, 2)")

    # put_prolog_argument(): an integer from the text, any term as it is, an atom
    @test raised(() -> X.pl_send(ld, p, term("note(\"3\", f(Y, y), abc)"))) == (true, 0)
    @test prove("sent(note(3, f(Z, y), abc), _), var(Z)")
    v = got(p, "triple(4)")
    @test v != 0 && same(v, "12")
    @test !X.pl_get(ld, p, term("triple(4)"), term("13"))
    r, ex = raised(() -> X.pl_send(ld, p, term("fails")))
    @test r === false && same(ex, "ball")
    r, ex = raised(() -> X.pl_send(ld, p, term("note(hello, t, abc)")))
    @test r === false &&
        fits(ex, with(p, "error(pce(argument_type, [_, 1, _, _, hello]), send(P, _))"))
    r, ex = raised(() -> X.pl_send(ld, p, term("note(1)")))         # put_default(), C 2124
    @test r === false && fits(ex, "error(pce(missing_argument, _), _)")
    r, ex = raised(() -> X.pl_send(ld, p, term("note(1, t, @(s13x40_none))")))
    @test r === false && fits(ex, "error(existence_error(pce(object), @(s13x40_none)), _)")
    r, ex = raised(() -> X.pl_pce_method_implementation(ld, term("f(x)"), fresh()))
    @test r === false                                               # a warning, C 3233
    @test X.TheThreadData().current_goal === nothing                # every goal was taken back
end

@testset "@prolog: PrologSend and PrologGet (C 3000-3170, 3391-3440)" begin
    note(args...) =
        X.PrologSend(S.PROLOG, name("s13x40_note"), length(args), X.PceAny[args...])
    @test prove("assertz((s13x40_note(A, B) :- assertz(noted(A, B))))")
    @test prove("assertz((s13x40_next(A, B) :- B is A+1))")
    @test prove("assertz(s13x40_module:s13x40_next(_, other))")
    installed = S.pce_initialised
    S.pce_initialised = false
    @test !note(int(1), name("a"))                                  # C 3013
    @test X.PrologGet(S.PROLOG, name("s13x40_next"), 1, X.PceAny[int(1)]) === nothing
    S.pce_initialised = true                                        # install_pl2xpce() sets it
    @test note(int(1), name("a")) && prove("noted(1, a)")
    next(i) = X.PrologGet(S.PROLOG, name("s13x40_next"), 1, X.PceAny[int(i)])
    @test next(1) == int(2)
    old = X.setPrologContext(name("s13x40_module"))
    @test next(1) == X.instance(name("other"))
    @test X.setPrologContext(old) == X.instance(name("s13x40_module"))
    @test next(2) == int(3)
    # a goal in place of the name; with arguments it is called all the same, as the C does (3067)
    goal = X.makeTermHandle(ld, term("assertz(noted(goal, x))"))
    @test X.PrologSend(S.PROLOG, goal, 0, X.PceAny[]) && prove("noted(goal, x)")
    @test X.PrologSend(S.PROLOG, goal, 1, X.PceAny[int(1)]) &&
        prove("findall(Q, noted(goal, Q), [_, _])")
    S.pce_initialised = installed

    # getPrologContext(), C 3391
    th = X.pl2xpce_thread()
    @test th.DefaultModule == 0
    @test X.getPrologContext(S.PROLOG) == X.instance(X.NAME_user)
    @test X.getPrologContext(X.instance(X.GD.PCE)) == X.NIL
end

@testset "an exception that waits while Prolog is called (C 2972-2995)" begin
    LK.PL_clear_exception(ld)
    @test X.save_pending_exception(ld) == 0
    LK.PL_raise_exception(ld, term("first"))
    saved = X.save_pending_exception(ld)
    @test saved != 0 && LK.PL_exception(ld, 0) == 0
    _, ex = raised(
        () -> (
            LK.PL_raise_exception(ld, term("second"));
            X.restore_pending_exception(ld, saved)
        )
    )
    @test same(ex, "second")                                        # a new one is not replaced
    LK.PL_clear_exception(ld)
    X.restore_pending_exception(ld, saved)
    @test same(LK.PL_exception(ld, 0), "first")
    LK.PL_clear_exception(ld)
end

@testset "class prolog_term (C 1555-1670, 4011)" begin
    h(text) = X.makeTermHandle(ld, term(text))
    # as write/1; a text of wide characters, as cToPceStringW() makes it (itf/interface.c), so strName() is not for it
    data = X.StringObj(X.getPrintNameProlog(h("f('A b', [1])"))).data
    @test X.isstrW(data) &&
        String([Char(X.str_fetch(data, i)) for i in 0:(data.s_size - 1)]) == "f(A b,[1])"
    @test X.equalProlog(h("f(a)"), h("f(a)"))
    @test !X.equalProlog(h("f(a)"), h("f(b)"))
    @test X.equalProlog(h("a"), name("a"))                          # a name is the atom
    @test !X.equalProlog(h("a"), name("b"))
    @test !X.equalProlog(h("1"), int(1))                            # neither a term nor a name
    p = X.PrologTranslate(h("point(7, 8)"), nothing)
    @test X.instanceOfObject(p, X.GD.ClassPoint) && X.valInt(X.Point(p).y) == 8
    pce = X.instance(X.GD.PCE)
    @test X.PrologTranslate(pce, nothing) == pce                    # not ours
    r = X.makeRecordedTermHandle(ld, term("g(Y, Y)"))
    t = X.getTermHandle(ld, r)
    @test fits(t, "g(1, _)") && same(arg(t, 1), arg(t, 2))
    @test X.unlinkProlog(h("a"))                                    # a term reference: nothing to erase
end

@testset "pce_open/3: a stream over an object (C 3483-3545)" begin
    function opened(o, mode, flags)
        h = fresh()
        @test raised(() -> X.pl_pce_open(ld, o, term(mode), h)) == (true, 0)
        return LK.PL_get_stream(ld, h, UInt32(flags))
    end
    function write_to(o, mode, text)
        s = opened(o, mode, LK.SIO_OUTPUT)
        foreach(ch -> LK.Sputcode(Int(ch), s), text)
        LK.PL_release_stream(ld, s)
        @test LK.Sclose(s) == 0
    end
    content(o) =
        X.strName(X.getContentsTextBuffer(X.TextBuffer(denoted(o)), X.DEFAULT, X.DEFAULT))
    o = object("text_buffer(string(\"ab\\u03b1\\nc\"))")
    s = opened(o, "read", LK.SIO_INPUT)
    @test s.encoding == LK.ENC_WCHAR && s.flags & LK.SIO_TEXT != 0
    codes = Int[]
    while (c = LK.Sgetcode(s)) != -1
        push!(codes, c)
    end
    @test codes == [Int('a'), Int('b'), 0x3b1, 10, Int('c')]
    LK.PL_release_stream(ld, s)
    @test LK.Sclose(s) == 0
    o = object("text_buffer(string(abc))")
    write_to(o, "append", "de")
    @test content(o) == "abcde"
    write_to(o, "update", "X")                                      # inserted at the start, nothing is cut off
    @test content(o) == "Xabcde"
    write_to(o, "write", "new")                                     # PCE_TRUNC
    @test content(o) == "new"

    r, ex = raised(() -> X.pl_pce_open(ld, o, term("sideways"), fresh()))
    @test r === false && same(arg(ex, 1), "domain_error(io_mode, sideways)")
    r, ex = raised(() -> X.pl_pce_open(ld, o, fresh(), fresh()))    # EX_DOMAIN does not look for a variable
    @test r === false && fits(arg(ex, 1), "domain_error(io_mode, _)")
    p = object("point(1, 2)")
    raised(() -> X.pl_pce_open(ld, p, term("read"), fresh()))       # the first call compiles, which has its own `errno`
    r, ex = raised(() -> X.pl_pce_open(ld, p, term("read"), fresh()))
    @test r === false && fits(
        ex,
        with(
            p, "error(permission_error(open, object, P), context(_, 'Permission denied'))"
        )
    )
    # the methods of the stream, C 3440-3475
    @test X.Scontrol_pce(X.pce_stream(0), Int(LK.SIO_FLUSHOUTPUT), nothing) == 0
    @test X.Scontrol_pce(X.pce_stream(0), -5, nothing) == -1
end

@testset "vertices of a mesh (C 2655-2835)" begin
    a, c = fresh(), fresh()
    vertex(text) = begin
        f = fill(-1.0f0, 9)
        r, ex = raised(() -> X.get_mesh_vertex(ld, term(text), f, 1, a, c))
        @test f[9] == -1.0f0
        (r, ex == 0 ? f[1:8] : arg(ex, 1))
    end
    @test vertex("v(1, 2.5)") == (true, Float32[1, 2.5, 1, 1, 1, 1, 0, 0])
    @test vertex("v(1, 2, 3, 4)") == (true, Float32[1, 2, 1, 1, 1, 1, 3, 4])
    @test vertex("v(1, 2, rgba(255, 0, 51, 255))") ==
        (true, Float32[1, 2, 1, 0, 51 / 255.0f0, 1, 0, 0])
    @test vertex("v(1, 2, 0xff003300)") ==
        (true, Float32[1, 2, 1, 0, 51 / 255.0f0, 0, 0, 0])
    @test vertex("v(1, 2, 3, 4, 0xff)") == (true, Float32[1, 2, 0, 0, 0, 1, 3, 4])
    for (text, ball) in (
        ("w(1, 2)", "type_error(mesh_vertex, w(1, 2))"),
        ("v(1)", "type_error(mesh_vertex, v(1))"),
        ("v(a, 2)", "type_error(float, a)"),
        ("v(1, 2, 0x100000000)", "domain_error(rgba, 0x100000000)"),
        ("v(1, 2, -1)", "domain_error(rgba, -1)"),
        ("v(1, 2, red)", "type_error(rgba, red)"),
        ("v(1, 2, rgba(1, 2, 3, 256))", "domain_error(colour_component, 256)"),
        ("v(1, 2, rgba(1, x, 3, 4))", "type_error(integer, x)")
    )
        r, ex = vertex(text)
        @test r === false && same(ex, ball)
    end
    b = X.mesh_buffer{Float32}(Float32[], 0, 8, a, c)
    @test X.mesh_buffer_room(b, 0) && (b.size, length(b.data)) == (1024, 8 * 1024)
    @test X.mesh_buffer_room(b, 1023) && b.size == 1024
    @test X.mesh_buffer_room(b, 1024) && (b.size, length(b.data)) == (2048, 8 * 2048)
    triangle = "[v(0, 0), v(1, 0), v(0, 1)]"
    r, ex = raised(
        () -> X.pl_pce_sdl_mesh_set(ld, object("point(1, 2)"), term(triangle), term("[]"))
    )
    @test r === false && fits(arg(ex, 1), "type_error(sdl_mesh, _)")
    r, ex = raised(() -> X.pl_pce_sdl_mesh_set(ld, term("x"), term("none"), term("[]")))
    @test r === false && same(arg(ex, 1), "type_error(list, none)")
    r, ex = raised(
        () -> X.pl_pce_sdl_mesh_set(ld, term("x"), term(triangle), term("[0, a]"))
    )
    @test r === false && same(arg(ex, 1), "type_error(integer, a)")
end

@testset "the console is user_output and user_input (C 3745-3835)" begin
    @test printed(() -> X.pl_Cvprintf("%s=%d %.1f%c\n", ("x", 3, 1.25f0, 'z'))) ==
        "x=3 1.2z\n"
    @test printed(() -> X.pl_Cputchar(Int('q'))) == "q"
    @test printed(() -> (X.pl_Cputchar(Int('q')); X.pl_Cflush())) == "q"
    # SYNC 11.0.4: d4049f59b: nothing is written to the console of the frame that is updated
    state, debugging = X.S_terminal, X.GD.PCEdebugging
    fr = X.FrameObj(denoted(object("point(1, 2)")))         # stands for a frame: it is only compared
    b = X.rlc_data()
    function aimed(updating)
        out = ld.IO_streams[LK.SNO_USER_OUTPUT + 1]
        X.add_client_terminal(b, out, out)
        state.UpdatingFrame, b.in_updating_frame = fr, updating
        X.pl_Cvprintf("n=%d", (3,))
        return X.pl_Cputchar(33) == 33 || error("the character is the answer")
    end
    X.GD.PCEdebugging = true
    @test printed(() -> aimed(true)) == "" && printed(() -> aimed(false)) == "n=3!"
    X.GD.PCEdebugging = debugging
    state.UpdatingFrame = nothing
    X.remove_client_terminal(b)
    # each argument as Svfprintf() takes it
    @test X.va_value(Int32(3)) === Int64(3) && X.va_value(0x03) === UInt64(3) &&
        X.va_value(true) === UInt64(1)
    @test X.va_value(1.5f0) === 1.5 && X.va_value('a') === Int64(97) &&
        X.va_value(nothing) === nothing

    old = ld.IO_streams[LK.SNO_USER_INPUT + 1]
    data = Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}("ab\ncd"))
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = LK.Sopenmem(ld, data, Ref(5), "r")
    line() = (
        b=zeros(UInt8, 10);
        r=X.pl_Cgetline(b, 10);
        r === nothing ? r : String(b[1:(findfirst(iszero, b) - 1)])
    )
    @test [line(), line(), line()] == ["ab\n", "cd", nothing]
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = old

    # DIVERGES 1: a thread without an engine writes to stderr
    file = tempname()
    LK.TLD_set_LD(nothing)
    try
        @test X.XPCE_OUTPUT() === nothing && X.XPCE_INPUT() === nothing
        @test X.pl_Cgetline(zeros(UInt8, 4), 4) === nothing
        open(
            io -> redirect_stderr(
                () -> (X.pl_Cvprintf("n=%d", (3,)); X.pl_Cputchar(33); X.pl_Cflush()),
                io
            ),
            file,
            "w"
        )
    finally
        LK.TLD_set_LD(ld)
    end
    @test read(file, String) == "n=3!"
end

@testset "PrologAction and PrologQuery (C 3839-3910)" begin
    handler = Ref(0)
    @test X.PrologAction(X.HOST_SIGNAL, (10, s -> handler[] += 1)) == X.PCE_SUCCEED     # DIVERGES (pinned here): installs nothing
    @test handler[] == 0
    @test X.PrologAction(X.HOST_CHECK_INTERRUPT, ()) == X.PCE_SUCCEED
    @test X.PrologAction(X.HOST_CONSOLE, ()) == X.PCE_FAIL          # default:
    @test X.PrologAction(99, ()) == X.PCE_FAIL
    seen = Int[]
    n = length(S.exit_hooks)
    @test X.PrologAction(X.HOST_ATEXIT, (rc -> (push!(seen, rc); 5),)) == X.PCE_SUCCEED
    @test length(S.exit_hooks) == n + 1 && isempty(seen)
    @test X.swi_halt_hook(Cint(3), Ptr{Cvoid}(UInt(n + 1))) === Cint(0)     # DIVERGES (pinned here): C returns the function's 5
    @test seen == [3]
    pop!(S.exit_hooks)
    push!(S.exit_hooks, rc -> 0)                                    # its place stays taken: the kernel has the number
    value = X.PceCValue()
    @test X.PrologQuery(X.HOST_ENCODING, value)
    @test value.integer == LK.PL_query(gd, ld, LK.PL_QUERY_ENCODING)
    @test !X.PrologQuery(X.HOST_CONSOLE, value)
end

@testset "nodes of the profiler (C 3936-4000; DIVERGES: objects entered by address)" begin
    p = object("point(1, 2)")
    node(t) = begin
        r = Ref{Ptr{Cvoid}}(Ptr{Cvoid}(1))
        ok = GC.@preserve r X.get_prof_node(ld, t, Base.unsafe_convert(Ptr{Ptr{Cvoid}}, r))
        (ok, r[])
    end
    ok, impl = node(p)
    @test ok && impl == Ptr{Cvoid}(X.instance(denoted(p)).address)
    @test S.prof_objects[impl] === X.instance(denoted(p))
    t = fresh()
    @test X.unify_prof_node(t, impl) && same(t, p)
    @test node(term("@(pce)"))[1]
    @test !node(term("point(1, 2)"))[1]
    @test X.prof_pointer(nothing) == C_NULL
end

# S13XSURV1: what the rows of test_s13xrows3 see, for a machine without SDL3. The answers are those of swipl 11.1.0 with xpce
# (test_s13xrows3.out has the first two).
@testset "a division by zero in a method is the signal error" begin
    n = object("number(5)")
    r, ex = raised(() -> X.pl_send(ld, n, term("divide(0)")))
    @test !r && ex != 0 && fits(ex, "error(signal(fpe, 8), _)")
end

@testset "an element that is no member is the id of the error" begin
    c = object("chain(a, b)")
    r, ex = raised(() -> X.pl_send(ld, c, term("after(1, 2)")))
    @test !r && ex != 0 && fits(ex, "error(pce(unknown_error, [no_member, 1]), _)")
end

@testset "a raise closes its foreign frame (DIVERGES: see ThrowException)" begin
    before = fresh()
    r = X.ThrowException(ld, X.EX_INSTANTIATION)
    LK.PL_clear_exception(ld)
    @test !r
    @test fresh() == before + 1
end

@testset "a chain is saved: the slots of its head, tail and current are no objects" begin
    mktempdir() do dir
        file = joinpath(dir, "chain.pce")
        c = object("chain(a, 1)")
        @test X.pl_send(ld, c, term("save_in_file('$file')"))
        @test filesize(file) > 0
    end
end

@testset "a colour without a name is no named colour" begin
    @test X.getNamedRGB(X.DEFAULT) === nothing
end

# an event reads SDL's clock (event.c initialiseEvent(), mclock()): a stand-in, so that no SDL3 is needed
Core.eval(X, :(SDL_GetTicks() = UInt64(0)))
@testset "generate_event takes a number as the event" begin
    b = object("box(10, 10)")
    r, ex = raised(() -> X.pl_send(ld, b, term("generate_event(65)")))
    @test !r && ex == 0                         # no window: the event is refused with a message
end

@testset "the contents of a stream of unknown size" begin
    a = object("audio_stream")
    v, ex = raised(() -> got(a, "contents"))
    @test v == 0 && ex == 0                     # nothing to read: a message and failure
end

@testset "the cube root is the C library's" begin
    libm(x) = ccall((:cbrt, X.LIBM), Float64, (Float64,), x)
    @test all(i -> X.c_cbrt(i / 1000) === libm(i / 1000), 1:20000)
end

LK.TLD_set_LD(nothing)

# S13XJET: sdl_dispatch_event() has the event by value (pcecall.c sdl_call_event answers false for any other event)
@testset "an event that is no call of in_pce_thread/1" begin
    @test !X.sdl_call_event(X.SDL_Event())
end
