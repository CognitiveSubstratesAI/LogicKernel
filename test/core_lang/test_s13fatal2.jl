# ORIGINAL: S13FATAL2's rows, the sites of swipl-devel 18168e629eab that call `sysError` or `fatalError` (pl-init.c:2110, :2121) and that no other test
# file reaches: pl-wam.c:345; pl-fli.c:2540, :2619, :3896; pl-gc.c:219, :874, :2749, :3271, :3492, :3579, :3582; pl-modul.c:1180; pl-supervisor.c:148;
# pl-arith.c:5322; pl-error.c:832; pl-init.c:479, :484, :568; pl-qlf.c:1794, :1821; os/pl-file.c:4005; os/pl-os.c:2965; os/pl-prologflag.c:2879.
# Every row reads the report behind the halt seam (test/fatal_seam.jl): a site that raises a Julia error, or that says nothing, fails. The texts are the
# C's formats: a swipl that reports them has ended. WHITE-BOX, but for the two rows marked SWIPL, which 10.1.20 answered (24 December 2026).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
include(joinpath(@__DIR__, "..", "qlf_error_text.jl"))  # `qlf_error_text`
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`

"The text `f()` writes to the `user_error` of `ld`."
function _s2_err(f, ld)::String
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    return buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
end

"A path of 2 bytes a character that is longer than PATH_MAX once in lower case (3 bytes a character): canonicalisePath refuses it."
const _S2_LONG = "\u023a"^1500

"""
What the `%s` of a report writes of the path `s`: each byte as a character (`text_next_char` of ENC_ANSI, os/pl-utf8.h:229). SWIPL: `swipl -x \u023a`
in a UTF-8 locale reports `Could not open resource database "\u00c8\u00ba"`.
"""
_s2_said(s::String)::String = join(Char(b) for b in codeunits(s))

"The report of the collect phase of a new engine, whose counters `change!(st, sw)` made wrong after the trail phase, as garbageCollect runs the phases."
function _s2_collect(change!)::String
    ld = fatal_engine()
    vm = LK.vm_state()
    st = LK.gc_mark_counts()
    LK.mark_phase(ld, st, vm)
    ts = LK.gc_trail_begin!(ld)
    LK.tag_trail(ld, ts)
    sw = LK.gc_sweep_counts()
    LK.gc_trail_phase(ld, st, sw, ts, vm)
    change!(st, sw)
    return system_text(() -> LK.collect_phase(ld, st, sw, vm), ld)
end

@testset "PL_close_foreign_frame (pl-wam.c:345): no frame" begin
    ld = fatal_engine()
    @test system_text(() -> LK.PL_close_foreign_frame(ld, 0), ld) ==
        "system error: PL_close_foreign_frame(): illegal frame: 0"
end

@testset "pl-fli.c: a negative index (:2619, :3896), an arity no `int` holds (:2540)" begin
    ld = fatal_engine()
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    ok = Ref(true)
    @test fatal_text(() -> (ok[] = LK._PL_get_arg(ld, -1, t, a)), ld) ==
        "_PL_get_arg(): negative index: -1"
    @test !ok[]
    ok[] = true
    @test fatal_text(() -> (ok[] = LK.PL_unify_arg(ld, -2, t, a)), ld) ==
        "PL_unify_arg(): negative index: -2"
    @test !ok[]
    @test fatal_text(() -> (ok[] = LK.PL_unify_arg(ld, 0, t, a)), ld) == "" && !ok[]
    # a compound cell of that arity, without its arguments: only the functor is read. A new engine: a fatal error emptied the stacks (pl-init.c:1938)
    ld = fatal_engine()
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    big = Int(typemax(Int32)) + 1
    base = LK.allocGlobalCells!(ld, 2)
    ld.gstack[base] = LK.PL_new_functor_sz(ld, _rs("s2_big"), big)
    ld.gstack[base + 1] = LK.consPtr(base, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    LK._slot_from_cell!(ld, t + 1, base + 1)
    r = Ref{Any}(0)
    @test fatal_text(() -> (r[] = LK.PL_get_compound_name_arity(ld, t)), ld) ==
        "Arity out of range: $big"
    @test r[] === nothing
end

@testset "PL_error (pl-error.c:832): no foreign frame for the error term" begin
    ld = fatal_engine()
    ld.atoms_gc_active = true                                   # PL_open_foreign_frame answers 0,
    ld.GD.halt_cleaning = LK.CLN_PROLOG                         # to the clean-up too: it is left out, as inside itself (pl-init.c PL_cleanup)
    @test fatal_text(() -> LK.PL_error(ld, LK.ERR_INSTANTIATION), ld) ==
        "Cannot report error: no memory"
    ld.atoms_gc_active = false
end

@testset "pl-gc.c: the counters and the marks of a collection" begin
    ld = fatal_engine()
    base = LK.allocGlobalCells!(ld, 1)
    cell = LK.set_marked(LK.consPtr(base, LK.TAG_COMPOUND | LK.STG_GLOBAL))
    ld.gstack[base] = cell
    st = LK.gc_mark_counts()
    @test startswith(
        system_text(() -> LK.domark(ld, st, base), ld),
        "system error: marked twice: $base (*= 0x"
    )
    @test system_text(() -> LK.mark_variable(ld, st, base), ld) ==
        "system error: Attempt to mark twice"
    ld.gstack[base] = LK.clear_marked(cell)

    sw = LK.gc_sweep_counts()
    @test system_text(() -> LK.gc_check_trail_chains(ld, sw), ld) == ""
    sw.relocation_cells = 1
    @test system_text(() -> LK.gc_check_trail_chains(ld, sw), ld) ==
        "system error: After trail: relocation cells = 1; relocated_cells = 0\n"

    st = LK.gc_mark_counts()
    st.local_marked = 3
    @test system_text(
        () -> LK.sweep_stacks(ld, st, LK.gc_sweep_counts(), LK.vm_state()), ld
    ) ==
        "system error: local_marked = 3"

    ld = fatal_engine()                                         # nothing is marked: the compaction moves nothing
    sw = LK.gc_sweep_counts()
    sw.relocation_cells = 2
    @test system_text(() -> LK.compact_global(ld, LK.gc_mark_counts(), sw), ld) ==
        "system error: After down phase: relocation_cells = 2; relocated_cells = 0"
    @test _s2_collect((st, sw) -> nothing) == ""
    @test _s2_collect((st, sw) -> (sw.relocation_chains += 1)) ==
        "system error: relocation chains = 1"
    m = match(
        r"^system error: relocation cells = (\d+); relocated_cells = (\d+), needs_relocation = (\d+)\n\t$",
        _s2_collect((st, sw) -> (st.needs_relocation += 1))
    )
    @test m !== nothing && m[1] == m[2] && parse(Int, m[3]) == parse(Int, m[1]) + 1
end

@testset "find_modules_with_defs (pl-modul.c:1180): default modules that name one another" begin
    ld = fatal_engine()
    gd = ld.GD
    LK.PL_open_foreign_frame(ld)
    tmp = LK.PL_new_term_refs(ld, 3)
    lst = LK.PL_new_term_ref(ld)
    ok = Ref(true)
    none = ntuple(_ -> (UInt64(0), 0, LK.term_t(0)), LK.MAX_TARGETS)      # no target in use: count 0
    find(l) = system_text(
        () -> (
            ok[] = LK.find_modules_with_defs(
                gd, ld, LK.MODULE_user(gd), 0, none, tmp, lst, l
            )
        ), ld
    )
    @test find(-1) == "system error: OOPS loop in default modules???\n"
    @test !ok[]
end

@testset "createForeignSupervisor (pl-supervisor.c:148): more arguments than MAX_FLI_ARGS, with an engine and with none" begin
    ld = fatal_engine()
    def = LK.PL_predicate(ld, "s2_f", LK.MAX_FLI_ARGS + 1, "user").definition
    def.flags |= LK.P_FOREIGN
    def.impl_foreign_function = 1                       # as PL_register_foreign stores it before the call
    ok = Ref(true)
    many = "system error: Too many arguments to foreign function s2_f/11 (>10)"
    @test system_text(() -> (ok[] = LK.createForeignSupervisor!(def, 1, ld)), ld) == many
    @test !ok[]
    @test no_engine_text(() -> LK.createForeignSupervisor!(def, 1)) == "ERROR: " * many
end

@testset "ar_func_n (pl-arith.c:5322): four arguments; the arguments are dropped" begin
    ld = fatal_engine()
    foreach(_ -> LK._number_alloc!(ld), 1:4)
    top = ld.arith_top
    ok = Ref(true)
    @test system_text(() -> (ok[] = LK.ar_func_n(ld, 0, 4)), ld) ==
        "system error: Too many arguments to arithmetic function"
    @test !ok[]
    @test ld.arith_top == top - 4
end

@testset "call_iri_hook (os/pl-file.c:4005): '\$iri':iri_hook/4 has no clause" begin
    ld = fatal_engine()
    gd = ld.GD
    def = LK.PL_predicate(ld, "iri_hook", 4, "\$iri").definition
    LK.removeClausesPredicate!(gd, ld, def, 0, false)
    LK.PL_open_foreign_frame(ld)
    argv = LK.PL_new_term_refs(ld, 4)
    r = Ref{Any}(0)
    @test system_text(
        () -> (
            r[] = LK.call_iri_hook(
                gd, ld, argv, LK.IRI_TIME, 0, LK.mk_nil(typeof(gd).parameters[1]), 0
            )
        ), ld
    ) == "system error: IRI scheme handler not yet installed"
    @test r[] === nothing
end

@testset "pl-qlf.c:1794, :1821: a moved path longer than PATH_MAX, a path that cannot be made canonical" begin
    ld = fatal_engine()
    st = LK.wic_state{_R}()
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)   # pushPathTranslation's
    st.load_state.has_moved = true
    st.load_state.save_dir = "/old"
    st.load_state.load_dir = "/" * "y"^LK.PATH_MAX
    @test LK.qlfFixSourcePath(ld, st, "/old/x") === nothing
    @test qlf_error_text(ld) == "Path name too long: /old/x"
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
    st.load_state.has_moved = false
    @test LK.qlfFixSourcePath(ld, st, "/" * _S2_LONG) === nothing
    # canonicaliseFileName (pl-os.c) has raised its own error by then, and qlfError keeps a pending one (`PL_exception(0)`)
    @test st.read_error
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    formal, what = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, ex, formal)
    name, arity = LK.PL_get_name_arity(ld, formal)
    @test (String(LK.sym_text(name)), arity) == ("representation_error", 1)
    LK._PL_get_arg(ld, 1, formal, what)
    @test String(LK.sym_text(LK.PL_get_atom(ld, what))) == "max_path_length"
    LK.PL_clear_exception(ld)
end

@testset "pl-init.c:479, :484, :568: a home directory that does not fit" begin
    ld = fatal_engine()
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
    dir = joinpath(tempdir(), "s13fatal2_$(getpid())")          # no upper case: the flag folds the path
    mkpath(dir)
    try
        for link in (_S2_LONG, "/" * _S2_LONG)                  # relative to the directory, absolute
            write(joinpath(dir, LK.PLHOMEFILE), link)
            r = Ref{Any}(0)
            text = fatal_text(
                () -> (r[] = LK.findHomeFromExecutable(ld, joinpath(dir, "bin", "swipl"))),
                ld
            )
            @test startswith(text, "Path name too long: ")
            @test endswith(text, _s2_said(link))
            @test occursin(dir, text) == (link[1] != '/')
            @test r[] === nothing
        end
    finally
        rm(dir; recursive=true)
    end
    # the directory fits, its absolute name does not
    @test fatal_text(() -> LK.findRelHome(ld, "/" * _S2_LONG * "/y", "r"), ld) ==
        "Executable path name too long"
end

# SWIPL: `swipl ... -- $'a\xffb'` ends with "Could not set Prolog flag argv:\n\tcurrent locale cannot represent argv[9] (aÿb)"
@testset "setArgvPrologFlag (os/pl-prologflag.c:2879): an argument that is no valid text" begin
    ld = fatal_engine()
    argv = ["swipl", String(UInt8[0x61, 0xff, 0x62])]
    @test fatal_text(() -> LK._set_argv_prolog_flag!(ld.GD, ld, "s2_argv", argv), ld) ==
        "Could not set Prolog flag argv:\n\tcurrent locale cannot represent argv[1] (a\u00ffb)"
end

# SWIPL: with posix_shell '/nonexistent/sh', shell(true, X) reports "[FATAL ERROR: at ...\n\tFailed to execute /nonexistent/sh: No such file or directory]"
# from the child and raises error(shell(signal(6), true), context(shell/2, _)): only the child ends.
@testset "System (os/pl-os.c:2965): a shell that cannot be executed" begin
    ld = fatal_engine()
    gd = ld.GD
    gd.halt_exit = false
    LK.PL_open_foreign_frame(ld)
    LK.setPrologFlag(gd, "posix_shell", LK.FT_ATOM, "/nonexistent/sh")
    r = Ref(0)
    text = _s2_err(() -> (r[] = LK.System(ld, "true")), ld)
    @test endswith(
        text, "\n\tFailed to execute /nonexistent/sh: No such file or directory]\n"
    )
    @test startswith(text, "[FATAL ERROR: at ")
    @test r[] == 1
    @test isempty(gd.halt_exited)                               # this process goes on
    @test ld.exception_term != 0
    @test occursin("(shell (signal 6) true)", string(lk_answer(ld, ld.exception_term)))
end
