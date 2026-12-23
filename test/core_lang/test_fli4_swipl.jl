# ORIGINAL: white-box rows of FLI5 (src/pl-fli.jl): the API stubs `<name>_api` of pl-fli.c, piece S3 of the FLI1 plan and PL_is_list
# (PL_get_functor, PL_get_attr, PL_get_list, PL_get_nil, PL_is_variable, PL_is_atom, PL_is_attvar, PL_is_list) over the gate of FLI2
# (pl-fli.h `validateAPI`, `valid_term_t`, `valid_user_term_t`) on an unbooted database — no swipl-devel counterpart for a C call.
# test/core_lang/test_fli4_swipl.jl — what swipl 10.1.20 can answer is asked of it: the values of the tables below were read from
# the pin build (libswipl 18168e62, `PL_initialise`, a term made by `PL_put_*` / `PL_cons_*` / `put_attr/3`, then each function,
# run 2026-12-11 through python ctypes, every `restype` set to c_bool). A stub is its LD form once the gate has run, so each row
# asks two things: the stub returns what its LD form returns on the same handle, and the value is the one swipl answered. A bad
# handle ends the process through `PL_api_error` in swipl; the kernel raises a Julia `error` with the finished message
# (`_api_error`), and the rows read the message (the three texts of `valid_term_t`; FLI2's, FLI3's
# and NEXT10's rows hold the wording of each check). The attribute handle of `PL_get_attr` is read through the LD form only: its
# layout is the kernel's (a reference to the attribute cell), swipl's is the `att/3` term.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _F4 = lk_term_type(Union{Int64, Float64, String})
_f4a(x::String) = lk_sym(_F4, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f4_engine()
    gd = LK.setupProlog(_F4)
    ld = LK.PL_local_data{_F4}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# every error these rows ask for is `PL_api_error` (pl-init.c `vsysError("API", …)`): the text after its prefix
"The message of the Julia `error` `f` raises, or `nothing` when it returns."
function _f4_err(f)
    try
        f()
        return nothing
    catch e
        e isa ErrorException || rethrow()
        api = "ERROR: API error: "
        return if startswith(e.msg, api)
            String(chopprefix(e.msg, api))
        else
            "not an API error: $(e.msg)"
        end
    end
end

# the three messages of `valid_term_t` (pl-fli.c), for the handle `t`
_f4_range(t) = "invalid term_t $t (out of range)"
_f4_freed(t) = "invalid term_t $t (freed)"
_f4_noframe(t) = "invalid term_t $t (not in any foreign frame)"

"A frame at `base` running the foreign predicate `name/arity` of the system module."
function _f4_frame(gd, ld, name::String, arity::Int, base::Int)
    def = LK.lookupProcedure(_f4a(name), arity, LK.MODULE_system(gd)).definition
    def.flags |= LK.P_FOREIGN
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

const _F4_ON = (ld) -> LK.setPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)
const _F4_OFF = (ld) -> LK.clearPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)

"A new term reference holding the atom `x`."
function _f4_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, _f4a(x))
    return t
end

"A new term reference holding `[]`."
function _f4_nil(ld)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, t)
    return t
end

"A new term reference holding a fresh variable."
function _f4_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, t)
    return t
end

"The functor word of `name/arity`."
_f4_fd(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f4a(name)), arity)

"A new term reference holding `name(args...)` over the term references `args`."
function _f4_cmp(ld, name::String, args::Int...)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_functor(ld, t, _f4_fd(ld, name, length(args)), args...)
    return t
end

"A new term reference holding the list `[h]`."
function _f4_list1(ld, h::Int)
    nil = _f4_nil(ld)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_list(ld, t, h, nil)
    return t
end

"A new term reference holding an attributed variable (`put_attr(X, a, 1)`)."
function _f4_attvar(ld)
    t = LK.PL_new_term_refs(ld, 1)
    x = LK.unRef(ld.slots[t + 1])
    LK.put_new_attvar(
        ld, x, LK._atom_word!(ld, _f4a("a")), (LK.DU_VALUE, LK.consInt(Int64(1)), 0)
    )
    return t
end

"A functor answer as `(name text, arity)`, or `nothing`."
function _f4_fn(fn)
    fn === nothing && return nothing
    return (String(lk_name(fn[1])), fn[2])
end

# the five Boolean one-handle stubs, with the LD form each calls, in the order of the rows' tuples
const _F4_LD = (
    LK.PL_get_nil, LK.PL_is_variable, LK.PL_is_atom, LK.PL_is_attvar, LK.PL_is_list
)
const _F4_API = (
    LK.PL_get_nil_api,
    LK.PL_is_variable_api,
    LK.PL_is_atom_api,
    LK.PL_is_attvar_api,
    LK.PL_is_list_api
)
const _F4_NAMES = ("get_nil", "is_variable", "is_atom", "is_attvar", "is_list")
# every stub that takes one handle and checks it as a term reference
const _F4_ONE = (
    "PL_get_functor_api" => LK.PL_get_functor_api, "PL_get_nil_api" => LK.PL_get_nil_api,
    "PL_is_variable_api" => LK.PL_is_variable_api, "PL_is_atom_api" => LK.PL_is_atom_api,
    "PL_is_attvar_api" => LK.PL_is_attvar_api, "PL_is_list_api" => LK.PL_is_list_api
)

@testset "FLI4 the Boolean stubs: the value of swipl 10.1.20 and of the LD form" begin
    gd, ld = _f4_engine()
    _F4_ON(ld)
    h_foo = _f4_atom(ld, "foo")
    h_nil = _f4_nil(ld)
    h_var = _f4_var(ld)
    h_one = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_int64(ld, h_one, 1)
    h_flt = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_float(ld, h_flt, 1.5)
    h_a = _f4_atom(ld, "a")
    h_b = _f4_atom(ld, "b")
    h_fab = _f4_cmp(ld, "f", h_a, h_b)
    h_la = _f4_list1(ld, h_a)
    h_av = _f4_attvar(ld)
    T, F = true, false
    # (label, handle, (get_nil, is_variable, is_atom, is_attvar, is_list)); pl-fli.c:2741 (PL_get_nil), 2822 (PL_is_variable),
    # 2834 (PL_is_atom: isTextAtom, so `[]` is none), 2859 (PL_is_attvar), 2957 (PL_is_list: a list cell or `[]`)
    rows = [
        ("foo", h_foo, (F, F, T, F, F)),
        ("[]", h_nil, (T, F, F, F, T)),
        ("X", h_var, (F, T, F, F, F)),
        ("1", h_one, (F, F, F, F, F)),
        ("1.5", h_flt, (F, F, F, F, F)),
        ("f(a,b)", h_fab, (F, F, F, F, F)),
        ("[a]", h_la, (F, F, F, F, T)),
        ("attvar", h_av, (F, T, F, T, F))
    ]
    for (label, h, want) in rows
        for i in 1:5
            got = _F4_API[i](ld, h)
            @test got === want[i]
            @test got === _F4_LD[i](ld, h)
        end
    end
    # the gate closed: the same answers (a stub is its LD form)
    _F4_OFF(ld)
    for (label, h, want) in rows
        for i in 1:5
            @test _F4_API[i](ld, h) === want[i]
        end
    end
end

@testset "FLI4 PL_get_functor_api (pl-fli.c:2581-2586)" begin
    gd, ld = _f4_engine()
    _F4_ON(ld)
    n = nothing
    h_foo = _f4_atom(ld, "foo")
    h_nil = _f4_nil(ld)
    h_var = _f4_var(ld)
    h_one = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_int64(ld, h_one, 1)
    h_flt = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_float(ld, h_flt, 1.5)
    h_a = _f4_atom(ld, "a")
    h_b = _f4_atom(ld, "b")
    h_fab = _f4_cmp(ld, "f", h_a, h_b)
    h_ga = _f4_cmp(ld, "g", h_a)
    h_la = _f4_list1(ld, h_a)
    h_av = _f4_attvar(ld)
    # swipl 10.1.20: an atom is name/0 (`[]` too: '[]'/0), a compound its functor, anything else false
    rows = [
        ("foo", h_foo, ("foo", 0)),
        ("[]", h_nil, ("[]", 0)),
        ("X", h_var, n),
        ("1", h_one, n),
        ("1.5", h_flt, n),
        ("f(a,b)", h_fab, ("f", 2)),
        ("g(a)", h_ga, ("g", 1)),
        ("[a]", h_la, ("[|]", 2)),
        ("attvar", h_av, n)
    ]
    for (label, h, want) in rows
        got = LK.PL_get_functor_api(ld, h)
        @test _f4_fn(got) == want
        @test _f4_fn(LK.PL_get_functor(ld, h)) == want
    end
    # the gate closed: a freed handle is read as its slot holds (the atom term_t_free), with no error
    _F4_OFF(ld)
    LK.PL_free_term_ref(ld, h_foo)                           # below the top: its slot holds term_t_free
    @test _f4_err(() -> LK.PL_get_functor_api(ld, h_foo)) === nothing
    @test _f4_fn(LK.PL_get_functor_api(ld, h_foo)) == _f4_fn(LK.PL_get_functor(ld, h_foo))
    @test _f4_fn(LK.PL_get_functor_api(ld, h_fab)) == ("f", 2)
end

@testset "FLI4 PL_get_list_api (pl-fli.c:2693-2699)" begin
    gd, ld = _f4_engine()
    h_a = _f4_atom(ld, "a")
    h_foo = _f4_atom(ld, "foo")
    h_nil = _f4_nil(ld)
    h_var = _f4_var(ld)
    h_one = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_int64(ld, h_one, 1)
    h_b = _f4_atom(ld, "b")
    h_fab = _f4_cmp(ld, "f", h_a, h_b)
    h_la = _f4_list1(ld, h_a)
    _F4_ON(ld)
    # swipl 10.1.20: [a] gives the head `a` and the tail `[]`; every other term, `[]` too, gives false
    hh = LK.PL_new_term_refs(ld, 1)
    tt = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_get_list_api(ld, h_la, hh, tt) === true
    @test lk_eq(LK.PL_get_atom(ld, hh), _f4a("a"))
    @test LK.PL_get_nil(ld, tt)
    for h in (h_foo, h_nil, h_var, h_one, h_fab)
        h1 = _f4_atom(ld, "keep_h")
        t1 = _f4_atom(ld, "keep_t")
        @test LK.PL_get_list_api(ld, h, h1, t1) === false
        @test lk_eq(LK.PL_get_atom(ld, h1), _f4a("keep_h"))    # a failed call leaves both handles as they were
        @test lk_eq(LK.PL_get_atom(ld, t1), _f4a("keep_t"))
    end
    # the order of the checks: l (a term reference), then h and t (the user's); the message names the first bad one
    @test _f4_err(() -> LK.PL_get_list_api(ld, -1, -2, -3)) ==
        _f4_range(-1)
    @test _f4_err(() -> LK.PL_get_list_api(ld, h_la, -2, -3)) ==
        _f4_range(-2)
    @test _f4_err(() -> LK.PL_get_list_api(ld, h_la, hh, -3)) ==
        _f4_range(-3)
    @test _f4_err(() -> LK.PL_get_list_api(ld, -1, hh, tt)) ==
        _f4_range(-1)
    @test _f4_err(() -> LK.PL_get_list_api(ld, h_la, -2, tt)) ==
        _f4_range(-2)
    # a freed l, h or t: bad with the gate open, used as it is with the gate closed
    top = ld.lTop
    h2 = _f4_atom(ld, "x")
    t2 = _f4_atom(ld, "y")
    l2 = _f4_list1(ld, h_a)
    LK.PL_free_term_ref(ld, h2)                              # below the top: freed, its slot holds term_t_free
    LK.PL_free_term_ref(ld, t2)
    @test _f4_err(() -> LK.PL_get_list_api(ld, l2, h2, tt)) ==
        _f4_freed(h2)
    @test _f4_err(() -> LK.PL_get_list_api(ld, l2, hh, t2)) ==
        _f4_freed(t2)
    @test _f4_err(() -> LK.PL_get_list_api(ld, h2, hh, tt)) ==
        _f4_freed(h2)
    _F4_OFF(ld)
    @test LK.PL_get_list_api(ld, l2, h2, t2) === true
    @test lk_eq(LK.PL_get_atom(ld, h2), _f4a("a"))
end

@testset "FLI4 PL_get_attr_api (pl-fli.c:2667-2672)" begin
    gd, ld = _f4_engine()
    h_av = _f4_attvar(ld)
    h_var = _f4_var(ld)
    h_foo = _f4_atom(ld, "foo")
    al = LK.PL_new_term_refs(ld, 1)
    al2 = LK.PL_new_term_refs(ld, 1)
    _F4_ON(ld)
    # swipl 10.1.20: the attribute term of an attributed variable (true); an ordinary variable and any other term give false
    @test LK.PL_get_attr(ld, h_av, al) === true
    @test LK.PL_get_attr_api(ld, h_av, al2) === true
    @test ld.slots[al2 + 1] == ld.slots[al + 1]              # the stub put what the LD form put
    @test LK.PL_get_attr_api(ld, h_var, al2) === false
    @test LK.PL_get_attr_api(ld, h_foo, al2) === false
    @test ld.slots[al2 + 1] == ld.slots[al + 1]              # a failed call leaves `a` as it was
    # the order of the checks: t (a term reference), then a (the user's)
    @test _f4_err(() -> LK.PL_get_attr_api(ld, -1, -2)) ==
        _f4_range(-1)
    @test _f4_err(() -> LK.PL_get_attr_api(ld, h_av, -2)) ==
        _f4_range(-2)
    @test _f4_err(() -> LK.PL_get_attr_api(ld, -1, al)) ==
        _f4_range(-1)
    # a freed `a` is bad as a user handle; with the gate closed the attribute is put into it
    t2 = _f4_atom(ld, "gone")
    t3 = _f4_atom(ld, "keep")
    LK.PL_free_term_ref(ld, t2)                              # below the top: freed
    @test _f4_err(() -> LK.PL_get_attr_api(ld, h_av, t2)) == _f4_freed(t2)
    @test _f4_err(() -> LK.PL_get_attr_api(ld, t2, al)) == _f4_freed(t2)
    _F4_OFF(ld)
    @test LK.PL_get_attr_api(ld, h_av, t2) === true
    @test ld.slots[t2 + 1] == ld.slots[al + 1]
end

@testset "FLI4 a bad handle: the gate of every one-handle stub" begin
    gd, ld = _f4_engine()
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t, _f4a("x1"))
    LK.PL_put_atom(ld, t + 1, _f4a("x2"))
    LK.PL_put_atom(ld, t + 2, _f4a("x3"))
    LK.PL_free_term_ref(ld, t + 1)                           # a middle handle: freed, its slot holds term_t_free
    @test ld.slots[t + 2] == LK.builtin_atom("term_t_free")
    p = ld.lTop                                              # above the frame's last reference
    top0 = ld.lTop
    _F4_ON(ld)
    for (name, f) in _F4_ONE
        @test _f4_err(() -> f(ld, -1)) == _f4_range(-1)
        @test _f4_err(() -> f(ld, t + 1)) == _f4_freed(t + 1)
        @test _f4_err(() -> f(ld, p)) == _f4_noframe(p)
        @test ld.lTop == top0                                # a bad handle edits nothing
    end
    # the good handles pass the gate
    for (name, f) in _F4_ONE
        @test _f4_err(() -> f(ld, t)) === nothing
    end
    # the gate closed: a freed handle is no error (the slot holds the atom term_t_free, a text atom)
    _F4_OFF(ld)
    for (name, f) in _F4_ONE
        @test _f4_err(() -> f(ld, t + 1)) === nothing
    end
    @test LK.PL_is_atom_api(ld, t + 1) === LK.PL_is_atom(ld, t + 1)
    @test LK.PL_is_variable_api(ld, t + 1) === false
end

@testset "FLI4 a foreign predicate's argument is a term_t, no user term_t" begin
    gd, ld = _f4_engine()
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, _f4a("ax"))
    LK.PL_put_atom(ld, t + 1, _f4a("ay"))
    h = _f4_list1(ld, t)                                     # the handles the rows need, made before the frame
    b = ld.lTop
    fr = _f4_frame(gd, ld, "f4_fa", 2, b)
    # a frame without parent is a query's top frame (pl-inline.h `parentFrame`): the walk of `in_foreign_argv` ends there
    q = LK.pushQuery!(ld, b - LK.QF_TOP_FRAME)
    ld.queries[q].saved_environment = 0
    ld.environment_frame = fr
    a0 = LK.argFrameP(b, 0)
    @test a0 > ld.lTop
    LK.PL_put_atom(ld, a0, _f4a("ab"))
    _F4_ON(ld)
    # every plain check passes the argument, and each stub answers as its LD form does
    for (name, f) in _F4_ONE
        @test _f4_err(() -> f(ld, a0)) === nothing
    end
    for i in 1:5
        @test _F4_API[i](ld, a0) === _F4_LD[i](ld, a0)
    end
    @test LK.PL_is_atom_api(ld, a0) === true
    # PL_get_attr and PL_get_list check `t` and `l` as plain handles and `a`, `h`, `t` as the user's: an argument is none of those
    @test LK.PL_get_attr_api(ld, a0, t) === false
    @test _f4_err(() -> LK.PL_get_attr_api(ld, t, a0)) ==
        _f4_noframe(a0)
    @test LK.PL_get_list_api(ld, a0, t, t + 1) === false     # `l` as the argument passes the plain check
    @test _f4_err(() -> LK.PL_get_list_api(ld, h, a0, t + 1)) ==
        _f4_noframe(a0)
    @test _f4_err(() -> LK.PL_get_list_api(ld, h, t, a0)) ==
        _f4_noframe(a0)
    ld.environment_frame = 0
    ld.nqueries -= 1                                        # the query of the fixture
    ld.nframes = 0
end
