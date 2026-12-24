# ORIGINAL: white-box rows of the pl-fli.c functions FLIGAP1/FLIGAP2 write (unwind hooks, initialise hooks, the API checks, extension
# registration, PL_free_blob with the `release` field of PL_blob_t, PL_dispatch_hook, input_on_stream, PL_dispatch with a hook)
# on an unbooted database — no swipl-devel counterpart for a C call of the foreign interface. Expected values are the C text's
# (pl-fli.c at 18168e629eab); where a row is the kernel's own representation (the freed name, the descriptor of a standard stream)
# its comment says so. NOT RUN when written (edit-only step): the first run may need a correction of an expectation.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _F2 = lk_term_type(Union{Int64, Float64, String})
_f2a(x::String) = lk_sym(_F2, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f2_engine()
    gd = LK.setupProlog(_F2)
    ld = LK.PL_local_data{_F2}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A new term reference holding the atom `x`."
function _f2_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _f2a(x))
    return t
end

"The text of the API error `f` ends the process with, or `nothing` when it returns."
_f2_err(f, ld) = handle_text(f, ld)

@testset "PL_abort_hook, PL_abort_unhook, cleanAbortHooks, resetForeign (pl-fli.c)" begin
    _, ld = _f2_engine()
    log = Symbol[]
    h1() = push!(log, :h1)
    h2() = push!(log, :h2)
    h3() = push!(log, :h3)
    @test isempty(ld.fli_unwind_hooks)
    LK.resetForeign(ld)                                   # no hook: nothing happens
    @test isempty(log)
    LK.PL_abort_hook(ld, h1)
    LK.PL_abort_hook(ld, h2)
    LK.PL_abort_hook(ld, h1)                              # no dedup: upstream chains a new record each time
    LK.resetForeign(ld)
    @test log == [:h1, :h2, :h1]                          # oldest first
    # PL_abort_unhook removes the OLDEST match (the loop stops at the first) and answers true
    @test LK.PL_abort_unhook(ld, h1)
    empty!(log)
    LK.resetForeign(ld)
    @test log == [:h2, :h1]
    @test !LK.PL_abort_unhook(ld, h3)                     # none: false, the list is as before
    @test length(ld.fli_unwind_hooks) == 2
    @test LK.PL_abort_unhook(ld, h1) && LK.PL_abort_unhook(ld, h2)
    @test !LK.PL_abort_unhook(ld, h2)
    @test isempty(ld.fli_unwind_hooks)
    # a hook that adds a hook: the new one is called in the same pass (the walk reads the list as it grows)
    hadd() = (push!(log, :add); LK.PL_abort_hook(ld, h3))
    empty!(log)
    LK.PL_abort_hook(ld, hadd)
    LK.resetForeign(ld)
    @test log == [:add, :h3]
    @test length(ld.fli_unwind_hooks) == 2
    # cleanAbortHooks empties the list, so a later reset calls nothing
    LK.cleanAbortHooks(ld)
    @test isempty(ld.fli_unwind_hooks)
    empty!(log)
    LK.resetForeign(ld)
    @test isempty(log)
end

@testset "PL_initialise_hook, initialiseForeign, cleanupInitialiseHooks (pl-fli.c)" begin
    gd, _ = _f2_engine()
    seen = Tuple[]
    f(argc, argv) = push!(seen, (:f, argc, copy(argv)))
    g(argc, argv) = push!(seen, (:g, argc, copy(argv)))
    @test isempty(gd.foreign_initialise_hooks)
    LK.initialiseForeign(gd, String[])                    # no hook: nothing happens
    @test isempty(seen)
    LK.PL_initialise_hook(gd, f)
    LK.PL_initialise_hook(gd, g)
    LK.PL_initialise_hook(gd, f)                          # "already there": no second record
    @test length(gd.foreign_initialise_hooks) == 2
    LK.initialiseForeign(gd, ["swipl", "-q"])
    @test seen == [(:f, 2, ["swipl", "-q"]), (:g, 2, ["swipl", "-q"])]   # oldest first, argc then argv
    # a hook that adds a hook during the walk: the new one is called in the same pass
    empty!(seen)
    h(argc, argv) = (
        push!(seen, (:h, argc, copy(argv)));
        LK.PL_initialise_hook(gd, (a, b) -> push!(seen, (:late, a, copy(b))))
    )
    LK.cleanupInitialiseHooks(gd)
    @test isempty(gd.foreign_initialise_hooks)
    LK.PL_initialise_hook(gd, h)
    LK.initialiseForeign(gd, ["x"])
    @test [s[1] for s in seen] == [:h, :late]
    LK.cleanupInitialiseHooks(gd)
    empty!(seen)
    LK.initialiseForeign(gd, ["x"])
    @test isempty(seen)
end

@testset "check_term_t, check_user_term_t, in_foreign_argv, in_query_arguments (pl-fli.c, O_VALIDATE_API)" begin
    _, ld = _f2_engine()
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.check_term_t(ld, t) === nothing              # in the foreign frame the engine opened
    @test LK.check_user_term_t(ld, t) === nothing
    @test !LK.in_foreign_argv(ld, t)                      # no environment frame: no foreign predicate running
    @test !LK.in_query_arguments(ld, t)                   # no query open
    for bad in (-1, ld.lMax)
        m = _f2_err(() -> LK.check_term_t(ld, bad), ld)
        @test m isa String && occursin("out of range", m)
        m = _f2_err(() -> LK.check_user_term_t(ld, bad), ld)
        @test m isa String && occursin("out of range", m)
    end
    # freed: a reference that is not the last one is marked `ATOM_term_t_free` by PL_free_term_ref (pl-fli.c check_term_t, `*p == ATOM_term_t_free`)
    t1 = LK.PL_new_term_refs(ld, 1)
    t2 = LK.PL_new_term_refs(ld, 1)
    LK.PL_free_term_ref(ld, t1)
    for chk in (LK.check_term_t, LK.check_user_term_t)
        m = _f2_err(() -> chk(ld, t1), ld)
        @test m isa String && occursin("(freed)", m)
    end
    @test LK.check_term_t(ld, t2) === nothing
    @test LK.check_user_term_t(ld, t2) === nothing
    # in range, not freed, in no frame: the position just above the top of the local stack (UNVERIFIED: the slot there holds no freed marker)
    top = ld.lTop
    if top < ld.lMax && top < length(ld.slots)
        for chk in (LK.check_term_t, LK.check_user_term_t)
            m = _f2_err(() -> chk(ld, top), ld)
            @test m isa String && occursin("not in any foreign frame", m)
        end
    end
end

@testset "check_functor_t, check_atom_t, check_dict_key (pl-fli.c, O_VALIDATE_API)" begin
    _, ld = _f2_engine()
    a = _f2a("f2k")
    five = lk_gnd(_F2, 5)
    @test LK.check_atom_t(ld, a) === nothing
    m = _f2_err(() -> LK.check_atom_t(ld, five), ld)
    @test m isa String && occursin("atom_t", m) && occursin("bad tag", m)
    @test LK.check_functor_t(ld, (a, 0)) === nothing
    @test LK.check_functor_t(ld, (a, LK.MAXARITY)) === nothing
    m = _f2_err(() -> LK.check_functor_t(ld, (a, -1)), ld)
    @test m isa String && occursin("functor_t", m) && occursin("out of range", m)
    m = _f2_err(() -> LK.check_functor_t(ld, (a, LK.MAXARITY + 1)), ld)
    @test m isa String && occursin("out of range", m)
    m = _f2_err(() -> LK.check_functor_t(ld, (five, 1)), ld)
    @test m isa String && occursin("bad tag", m)
    # check_dict_key copies upstream's `isTaggedInt(a)` test as is (see the handoff): an atom passes
    @test LK.check_dict_key(ld, a) === nothing
    # ... and a tagged integer is checked as an atom, which fails (the upstream test is `isTaggedInt(a)`, not its negation)
    m = _f2_err(() -> LK.check_dict_key(ld, five), ld)
    @test m isa String && occursin("atom_t", m) && occursin("bad tag", m)
end

@testset "PL_register_extensions, PL_register_foreign (pl-fli.c)" begin
    gd, ld = _f2_engine()
    ext = (LK.PL_extension("f2_ext", 2, LK.pl_get_flag2_va, LK.PL_FA_VARARGS),)
    @test LK.PL_register_extensions(gd, ld, ext, 500) === nothing
    user = LK.MODULE_user(gd)
    p = LK.isCurrentProcedure(LK.sym_key(_f2a("f2_ext")), 2, user)
    @test p !== nothing && (p.definition.flags & LK.P_FOREIGN) != 0
    # the deprecated name does the same, in a module
    ext2 = (LK.PL_extension("f2_ext2", 1, LK.pl_get_flag2_va, LK.PL_FA_VARARGS),)
    @test LK.PL_load_extensions(gd, ld, ext2, 600) === nothing
    @test LK.isCurrentProcedure(LK.sym_key(_f2a("f2_ext2")), 1, user) !== nothing
    # an entry k (1-based) of a table is bound at dispatch index first + k (src/pl-fli.jl bindExtensions)
    @test p.definition.impl_foreign_function == 501
    ext3 = (
        LK.PL_extension("f2_e1", 1, LK.pl_get_flag2_va, LK.PL_FA_VARARGS),
        LK.PL_extension("f2_e2", 2, LK.pl_get_flag2_va, LK.PL_FA_VARARGS)
    )
    @test LK.PL_register_extensions_in_module(gd, ld, "f2_emod", ext3, 800) === nothing
    em = LK.resolveModule(gd, ld, "f2_emod")
    e1 = LK.isCurrentProcedure(LK.sym_key(_f2a("f2_e1")), 1, em)
    e2 = LK.isCurrentProcedure(LK.sym_key(_f2a("f2_e2")), 2, em)
    @test e1 !== nothing && e1.definition.impl_foreign_function == 801
    @test e2 !== nothing && e2.definition.impl_foreign_function == 802
    @test LK.isCurrentProcedure(LK.sym_key(_f2a("f2_e1")), 1, user) === nothing   # not in user
    # PL_register_foreign by dispatch index: true, the predicate is foreign (UNVERIFIED: the index is read as `impl_foreign_function`)
    @test LK.PL_register_foreign(gd, ld, "f2_reg", 3, 700, LK.PL_FA_VARARGS)
    q = LK.isCurrentProcedure(LK.sym_key(_f2a("f2_reg")), 3, user)
    @test q !== nothing && (q.definition.flags & LK.P_FOREIGN) != 0
    @test q.definition.impl_foreign_function == 700
    @test LK.PL_register_foreign_in_module(
        gd, ld, "f2_mod", "f2_reg2", 0, 701, LK.PL_FA_VARARGS
    )
    m = LK.resolveModule(gd, ld, "f2_mod")
    @test LK.isCurrentProcedure(LK.sym_key(_f2a("f2_reg2")), 0, m) !== nothing
    # initForeign is idempotent: the wide-text blob type stays registered once
    n = length(gd.atoms.types)
    LK.initForeign(gd.atoms)
    @test length(gd.atoms.types) == n
end

@testset "blob_name_is_null (the freed-name representation, DIVERGES from upstream's NULL)" begin
    ncopy = LK.PL_blob_t(LK.PL_BLOB_NOCOPY, "f2_nc")
    @test ncopy.release === nothing                       # the two-field form: upstream's NULL release
    @test LK.blob_name_is_null(ncopy, 0, UInt8[])
    @test !LK.blob_name_is_null(ncopy, 3, UInt8[1, 2, 3])
    @test !LK.blob_name_is_null(ncopy, 0, UInt8[1])
    @test !LK.blob_name_is_null(ncopy, 3, UInt8[])         # a length with no name is not freed (the name test is part of it)
    @test !LK.blob_name_is_null(LK.PL_blob_t(UInt32(0), "f2_plain"), 0, UInt8[])   # only a PL_BLOB_NOCOPY blob is ever freed
    @test !LK.blob_name_is_null(LK.text_atom, 0, UInt8[])
end

@testset "PL_free_blob (pl-fli.c:4450)" begin
    _, ld = _f2_engine()
    data = UInt8[1, 2, 3, 4]
    calls = UInt64[]
    rel_true(_, a) = (push!(calls, a); true)
    rel_false(_, a) = (push!(calls, a); false)
    # no release hook: false, all is as before
    nohook = LK.PL_blob_t(LK.PL_BLOB_NOCOPY, "f2_nohook")
    b = LK.PL_new_blob(ld, data, 4, nohook)
    w = LK.blob_handle(b)
    @test !LK.PL_free_blob(ld, w)
    @test LK.PL_blob_data(ld.atoms, w)[2] == 4
    # a release hook but no PL_BLOB_NOCOPY: the hook is not asked
    plain = LK.PL_blob_t(
        LK.PL_BLOB_UNIQUE, "f2_plainrel", rel_true, nothing, nothing, nothing, nothing,
        nothing
    )
    b = LK.PL_new_blob(ld, data, 4, plain)
    @test !LK.PL_free_blob(ld, LK.blob_handle(b))
    @test isempty(calls)
    # a hook that refuses: false, the hook was called with the atom's word, the data stay
    refusing = LK.PL_blob_t(
        LK.PL_BLOB_NOCOPY, "f2_refuse", rel_false, nothing, nothing, nothing, nothing,
        nothing
    )
    b = LK.PL_new_blob(ld, data, 4, refusing)
    w = LK.blob_handle(b)
    reg = LK._blob_registration(ld.atoms, refusing)
    @test reg !== nothing && (@atomic reg.space) == 4 && (@atomic reg.live) == 1
    @test !LK.PL_free_blob(ld, w)
    @test calls == [w]
    d = LK.PL_blob_data(ld.atoms, w)
    @test d[2] == 4 && d[1][1:4] == data && (@atomic reg.space) == 4
    # a hook that releases: true, the length is 0, the name is NULL (the empty vector here), the type's space shrinks by the length
    empty!(calls)
    releasing = LK.PL_blob_t(
        LK.PL_BLOB_NOCOPY, "f2_release", rel_true, nothing, nothing, nothing, nothing,
        nothing
    )
    b = LK.PL_new_blob(ld, data, 4, releasing)
    w = LK.blob_handle(b)
    reg = LK._blob_registration(ld.atoms, releasing)
    @test (@atomic reg.space) == 4 && (@atomic reg.live) == 1
    @test LK.PL_free_blob(ld, w)
    @test calls == [w]
    d = LK.PL_blob_data(ld.atoms, w)
    @test d[2] == 0 && isempty(d[1]) && d[3].name == "f2_release"
    @test LK.blob_name_is_null(d[3], d[2], d[1])
    @test (@atomic reg.space) == 0 && (@atomic reg.live) == 1                 # PL_blob_gc_released: the space leaves, the atom is still live
    # a freed blob has no name: the hook is not asked again
    @test !LK.PL_free_blob(ld, w)
    @test calls == [w]
    # PL_get_blob of the term holding it reads the same freed record
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, b)
    r = LK.PL_get_blob(ld, t)
    @test r !== nothing && r[2] == 0 && isempty(r[1])
end

"Run `f(wfd)` with the process's file descriptor 0 replaced by the read end of a fresh pipe whose write end is `wfd`; restore it after."
function _f2_with_stdin_pipe(f)
    fds = Cint[0, 0]
    ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0 || error("pipe failed")
    saved = ccall(:dup, Cint, (Cint,), 0)
    ccall(:dup2, Cint, (Cint, Cint), fds[1], 0)
    try
        return f(fds[2])
    finally
        if saved >= 0
            ccall(:dup2, Cint, (Cint, Cint), saved, 0)
        else
            ccall(:close, Cint, (Cint,), 0)
        end
        saved >= 0 && ccall(:close, Cint, (Cint,), saved)
        ccall(:close, Cint, (Cint,), fds[1])
        ccall(:close, Cint, (Cint,), fds[2])
    end
end

"Write one byte to the file descriptor `wfd`."
_f2_write_byte(wfd) =
    ccall(:write, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), wfd, UInt8[0x61], 1)

# the hooks are C functions `int (*)(IOSTREAM *)`; each runs the Julia body the testset sets
const _F2_HOOK_BODY = Ref{Any}(identity)
const _F2_HOOK_SEEN = Any[]
_f2_hook_run(s::LK.IOSTREAM)::Cint = (_F2_HOOK_BODY[](s); Cint(1))
_f2_hook_seen(s::LK.IOSTREAM)::Cint = (push!(_F2_HOOK_SEEN, s); Cint(0))
_f2_run_ptr() = @cfunction(_f2_hook_run, Cint, (Ref{LK.IOSTREAM},))
_f2_seen_ptr() = @cfunction(_f2_hook_seen, Cint, (Ref{LK.IOSTREAM},))
# the pointer `_f2_install` installed: two `@cfunction` calls of one function need not give one address
const _F2_RUN_PTR = Ref{Ptr{Cvoid}}(C_NULL)
"Install the C hook that runs `body` on the stream."
function _f2_install(gd, body)
    _F2_HOOK_BODY[] = body
    _F2_RUN_PTR[] = _f2_run_ptr()
    return LK.PL_dispatch_hook(gd, _F2_RUN_PTR[])
end

@testset "PL_dispatch_hook, PL_dispatch with a hook (pl-fli.c:5665, :5739)" begin
    gd, ld = _f2_engine()
    in = LK.Suser_input(ld)
    seen = _F2_HOOK_SEEN
    empty!(seen)
    hook = _f2_seen_ptr()
    @test LK.PL_dispatch_hook(gd, hook) == C_NULL         # the old hook: NULL
    @test LK.PL_dispatch_hook(gd, hook) == hook           # the old hook is returned
    @test LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_INSTALLED)
    # PL_DISPATCH_NOWAIT: the hook once, with the stream
    @test LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_NOWAIT)
    @test length(seen) == 1 && seen[1] === in
    # no hook: INSTALLED false, every other mode true at once with no call
    @test LK.PL_dispatch_hook(gd, C_NULL) == hook
    empty!(seen)
    @test !LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_INSTALLED)
    @test LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_NOWAIT)
    @test LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_WAIT)
    @test isempty(seen)
    # a hook that leaves an exception: false (NOWAIT), as `PL_exception(0)` is true after it
    _f2_install(gd, s -> LK.PL_raise_exception(ld, _f2_atom(ld, "f2_boom")))
    @test !LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_NOWAIT)
    LK.PL_clear_exception(ld)
    @test LK.PL_dispatch_hook(gd, C_NULL) == _F2_RUN_PTR[]
end

@testset "input_on_stream, PL_dispatch(PL_DISPATCH_WAIT) (pl-fli.c:5687, :5739)" begin
    gd, ld = _f2_engine()
    in = LK.Suser_input(ld)
    @test LK._std_fileno(ld, in) == 0                     # Sinput: descriptor 0
    # a stream with no descriptor (a Julia IOBuffer): poll(2) skips descriptor -1, no input.
    # No PL_DISPATCH_WAIT on it: it would call the hook for ever, as C
    nofd = LK._std_stream(ld, IOBuffer("abc"), LK.SIO_INPUT)
    @test LK._std_fileno(ld, nofd) == -1
    @test !LK.input_on_stream(ld, nofd)
    # descriptor 0 = an empty pipe: no input; after a byte is written: input
    _f2_with_stdin_pipe() do wfd
        @test !LK.input_on_stream(ld, in)
        _f2_write_byte(wfd)
        @test LK.input_on_stream(ld, in)
    end
    # WAIT: the hook is called until input arrives; this one writes the byte on its second call
    n = Ref(0)
    _f2_with_stdin_pipe() do wfd
        _f2_install(gd, function (s)
            n[] += 1
            s === in || error("the hook got another stream")
            n[] == 2 && _f2_write_byte(wfd)
            return nothing
        end)
        @test LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_WAIT)
    end
    @test n[] == 2
    # WAIT with an exception left by the hook: false at once (the loop stops "rather than dispatch on")
    _f2_with_stdin_pipe() do wfd
        _f2_install(gd, s -> LK.PL_raise_exception(ld, _f2_atom(ld, "f2_boom2")))
        @test !LK.PL_dispatch(gd, ld, in, LK.PL_DISPATCH_WAIT)
    end
    LK.PL_clear_exception(ld)
end
