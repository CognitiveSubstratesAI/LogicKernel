# ORIGINAL: S13FATAL1's rows, the sites of swipl-devel 18168e629eab that call `fatalError` (pl-init.c:2121) and that no other test file reached:
# pl-fli.c:121 (VALID_INT_ARITY), :2662; pl-error.c:1014; pl-proc.c:2218; os/pl-option.c:264; pl-qlf.c:476, :543, :686, :880, :1801; and the forms of
# `fatalError` itself. Every row reads the report behind the halt seam (test/fatal_seam.jl): a site that raises a Julia error, or that says nothing, fails.
# The texts are the C's formats; swipl itself cannot answer them (its process ends there), so the rows are WHITE-BOX.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`

"A load state that reads `bytes`."
function _sf_state(bytes::Vector{UInt8})
    st = LK.wic_state{_R}()
    st.wicFile = "sf.qlf"
    st.wicFd = LK.Sopen_string(bytes, length(bytes), "r")
    LK.pushXrIdTable(st)                                        # as every load does before its first entry (pl-qlf.c:3961)
    return st
end

"A state with a load state, as qlfOpen's `pushPathTranslation` leaves it for `qlfFixSourcePath`."
function _sf_load_state()
    st = LK.wic_state{_R}()
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    return st
end

@testset "fatalError (pl-init.c:2121): the report, the end with 134, and a nested call that writes nothing" begin
    ld = fatal_engine()
    @test fatal_text(() -> LK.fatalError(ld, "one"), ld) == "one"
    @test ld.GD.halt_exited == [134]
    @test fatal_text(() -> (LK.fatalError(ld, "one"); LK.fatalError(ld, "two")), ld) ==
        "one"
    @test ld.GD.halt_exited == [134, 134, 134]
    @test fatal_text(() -> nothing, ld) == ""
    @test fatal_text(() -> LK.fatalError(nothing, "of the task")) == "of the task"
end

@testset "fatalError, sysError in a task with no engine: `ProcessEnded` with upstream's text, never the process' end" begin
    at = "[FATAL ERROR: at "
    for f in (() -> LK.fatalError("alone"), () -> LK.fatalError(nothing, "alone"))
        text = no_engine_text(f)
        @test startswith(text, at)
        @test endswith(text, "\n\talone]")
    end
    @test no_engine_text(() -> LK.sysError("alone")) == "ERROR: system error: alone"
    @test no_engine_text(() -> LK.PL_system_error("alone")) == "ERROR: system error: alone"
    # a site with this form (pl-alloc.c:794)
    text = no_engine_text(LK.outOfCore)
    @test startswith(text, at)
    @test occursin("\n\tCould not allocate memory: ", text)
end

@testset "sysError, PL_api_error (pl-init.c:2110, :2295) with an engine: the report and the end with 134" begin
    ld = fatal_engine()
    answer = Ref(true)
    @test system_text(() -> (answer[] = LK.sysError(ld, "one")), ld; whole=true) ==
        "system error: one"
    @test !answer[] && ld.GD.halt_exited == [134]
    ld = fatal_engine()
    @test system_text(() -> LK.PL_api_error(ld, "two"), ld; whole=true) == "API error: two"
    @test system_text(() -> LK.sysError("of the task")) == "system error: of the task"
    @test system_text(() -> LK.PL_system_error("of the task")) ==
        "system error: of the task"
end

@testset "pl-fli.c: an arity no `int` holds, a negative index" begin
    ld = fatal_engine()
    big = Int(typemax(Int32)) + 1
    f = LK.PL_new_functor_sz(ld, _rs("sf_big"), big)
    r = Ref(-1)
    @test fatal_text(() -> (r[] = LK.PL_functor_arity(ld, f)), ld) ==
        "Arity out of range: $big"
    @test r[] == -1                                             # it never returns
    ok = Ref(true)
    @test fatal_text(() -> (ok[] = LK.PL_get_arg(ld, -1, 1, 1)), ld) ==
        "PL_get_arg() negative index: -1"
    @test !ok[]
end

@testset "printMessagev (pl-error.c:1014): the recursion limit" begin
    ld = fatal_engine()
    ld.in_print_message = LK.OK_RECURSIVE * 3
    @test fatal_text(() -> LK.printMessagev(ld, :error, (_rs("x"),)), ld) ==
        "printMessage(): recursive call\n"
end

@testset "PL_scan_options (pl-option.c:264): more specifications than MAXOPTIONS" begin
    ld = fatal_engine()
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, t)
    specs(n) = ntuple(i -> LK.PL_option_t(Symbol("sf_o$i"), LK.OPT_BOOL), n)
    scan(n) = fatal_text(() -> LK.PL_scan_options(ld, t, 0, "sf", specs(n)), ld)
    @test scan(LK.MAXOPTIONS) == ""
    @test scan(LK.MAXOPTIONS + 1) == "PL_scan_options(): more than 64 options"
end

@testset "PL_meta_predicate (pl-proc.c:2218): a character that is no meta-argument, with an engine and with none" begin
    ld = fatal_engine()
    LK.PL_open_foreign_frame(ld)
    p = LK.PL_predicate(ld, "sf_meta", 1, "user")
    for text in (
        fatal_text(() -> LK.PL_meta_predicate(ld, p, "z"), ld),
        fatal_text(() -> LK.PL_meta_predicate(nothing, p, "z"))
    )
        @test startswith(text, "Invalid meta-argument for ")
        @test endswith(text, "sf_meta/1: z\n")
    end
end

@testset "pl-qlf.c: cut and malformed input of the load functions" begin
    ld = fatal_engine()
    said(f, bytes) = fatal_text(() -> f(_sf_state(bytes)), ld)
    # 0x84 is the length 2 (zigzag_encode, pl-qlf.c:589, with the end bit 0x80); 0x83 is -2, a huge `size_t`
    @test startswith(
        said(st -> LK.qlfGetString(ld, st.wicFd, false), UInt8[0x84, 0x61]),
        "Unexpected EOF on QLF file at offset "
    )
    @test startswith(
        said(st -> LK.getAtom(ld, st.wicFd, nothing), UInt8[0x84, 0x61]),
        "Unexpected EOF on intermediate code file at offset "
    )
    @test LK.qlfGetString(ld, _sf_state(UInt8[0x83, 0x61]).wicFd, false) === nothing
    @test said(st -> LK.getAtom(ld, st.wicFd, nothing), UInt8[0x83, 0x61]) ==       # allocHeapOrHalt(len) (pl-qlf.c:537)
        "Could not allocate memory: Cannot allocate memory"
    @test startswith(
        said(st -> LK.loadXR(ld, st), UInt8[99]), "Illegal XR entry at index "
    )
    # the API function has no engine: the calling task's
    @test fatal_text(() -> LK.PL_qlf_get_double(_sf_state(UInt8[0x01]).wicFd)) ==
        "Unexpected end-of-file in QLT file"
end

@testset "qlfFixSourcePath (pl-qlf.c:1801): a path longer than PATH_MAX" begin
    ld = fatal_engine()
    long = "/" * "x"^LK.PATH_MAX
    @test fatal_text(() -> LK.qlfFixSourcePath(ld, _sf_load_state(), long), ld) ==
        "Path name too long: $long"
end
