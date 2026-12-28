# ORIGINAL: a differential of library(sgml) (packages/sgml/sgml2pl.c, parser.c, error.c) against swipl 11.1.0
# test/library/test_s13divsgml_swipl.jl — one program (test_s13divsgml_swipl.pl: rows t(Name, Line), each row printing
# its own answer), the kernel's lines compared with test_s13divsgml_swipl.out, written from swipl (t60 and t74 on: from
# the C of 10.1.21, packages-sgml 13697a6fb, first asked with that C in swipl 10.1.20, now of 11.1.0): the option and domain
# errors with their contexts, the messages of the parser, name spaces, positions, white space modes, marked sections,
# short references, entities and the DTD properties. The other testsets are ours: the error ids that no predicate
# reaches, and the name of a location that is not a file.
# NOT RUN on the kernel when written (edit-only, S13DIVSGML): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SGD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SGD_PL = joinpath(@__DIR__, "test_s13divsgml_swipl.pl")
const _SGD_OUT = joinpath(@__DIR__, "test_s13divsgml_swipl.out")
const _SGD_NROWS = 125

"The kernel's lines `NAME ANSWER` of the rows, in a fresh database."
function _sgd_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SGD_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_SGD_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"`writeq` of the pending exception, which is cleared; `nothing` where none is pending. A variable is `_`."
function _sgd_exception(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    s = String(copy(LK.PL_get_chars(ld, ex, UInt32(LK.CVT_WRITEQ))))
    LK.PL_clear_exception(ld)
    return replace(s, r"\b_G?[0-9]+" => "_")
end

@testset "S13DIVSGML: options, errors, messages and declarations == swipl's answers (the .out)" begin
    want = readlines(_SGD_OUT)
    # non-vacuity: every row answered, answers and errors among them
    @test length(want) == _SGD_NROWS
    @test count(contains(" yes("), want) == 89 && count(contains(" ex("), want) == 35
    got = _sgd_kernel(_SGD)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13SYNCS: on_entity_ calls the entity call-back; an open_dtd parser is not a live parser" begin
    gd = LK.PL_global_data{_SGD}()
    ld = LK.PL_local_data{_SGD}(gd)
    # parser.c never calls `on_entity`, so no program reaches these (sgml2pl.c on_entity_)
    p = LK.new_dtd_parser(LK.parser_data{_SGD}, nothing)
    pd = LK.new_parser_data(gd, ld, p)
    fail = LK.PL_predicate(ld, "fail", 0, "system")
    @test LK.on_entity_(p, nothing, 65)                     # no call-back, no document
    pd.on_entity = fail
    pd.on_end = nothing
    @test !LK.on_entity_(p, nothing, 65)
    @test LK.PL_exception(ld, 0) == 0
    # the document term gets entity(Name) with the name as text, or entity(Code)
    pd.on_entity = nothing
    list = LK.new_term_ref(ld)
    pd.tail = LK.PL_copy_term_ref(ld, list)
    e = LK.dtd_entity()
    e.name = LK.dtd_add_symbol(p.dtd, UInt32[0x20ac, 0x4e2d])
    @test LK.on_entity_(p, e, 0) && LK.on_entity_(p, nothing, 65)
    @test LK.PL_unify_nil(ld, pd.tail)
    @test String(copy(LK.PL_get_chars(ld, list, UInt32(LK.CVT_WRITEQ | LK.REP_UTF8)))) ==
        "[entity('\u20ac\u4e2d'),entity(65)]"

    # free_env_stack pops down to `upto`
    a = LK.env(0, nothing)
    b = LK.env(0, a)
    pd.stack = LK.env(0, b)
    LK.free_env_stack(pd, a)
    @test pd.stack === a
    LK.free_env_stack(pd, nothing)
    @test pd.stack === nothing

    # with max_errors 0 the frame of the error is closed, and the error stays
    pd.max_errors = 0
    top = LK.PL_new_term_ref(ld)
    er = LK.dtd_error()
    er.severity = LK.ERS_ERROR
    er.plain_message = UInt32[UInt32(c) for c in "bad"]
    pd.tail = 0
    @test !LK.on_error_(p, er)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test LK.PL_new_term_ref(ld) == top + 1
end

@testset "S13DIVSGML: sgml2pl_error, every id" begin
    gd = LK.PL_global_data{_SGD}()
    ld = LK.PL_local_data{_SGD}(gd)
    x = LK.new_term_ref(ld)
    LK.PL_put_integer(ld, x, 7)
    v = LK.new_term_ref(ld)
    # the texts are error.c's own (no predicate raises ERR_ERRNO or ERR_FAIL): read, not asked from swipl
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_TYPE, "atom", x)
    @test _sgd_exception(ld) == "error(type_error(atom,7),_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_TYPE, "atom", v)
    @test _sgd_exception(ld) == "error(instantiation_error,_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_TYPE, "variable", v)
    @test _sgd_exception(ld) == "error(type_error(variable,_),_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_DOMAIN, "variable", v)
    @test _sgd_exception(ld) == "error(instantiation_error,_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_DOMAIN, "space", x)
    @test _sgd_exception(ld) == "error(domain_error(space,7),_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_EXISTENCE, "dtd", v)
    @test _sgd_exception(ld) == "error(existence_error(dtd,_),_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_FAIL, x)
    @test _sgd_exception(ld) == "error(goal_failed(7),_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_LIMIT, "max_errors", 3)
    @test _sgd_exception(ld) == "error(limit_exceeded(max_errors,3),_)"
    @test !LK.sgml2pl_error(ld, LK.SGML_ERR_MISC, "sgml", "Some text")
    @test _sgd_exception(ld) == "error(miscellaneous(sgml),context(_,'Some text'))"
    for (errno, formal) in (
        (Libc.ENOMEM, "resource_error(no_memory)"),
        (Libc.EACCES, "permission_error(open,file,'f.x')"),
        (Libc.ENOENT, "existence_error(file,'f.x')"),
        (Libc.EIO, "system_error")
    )
        @test !LK.sgml2pl_error(ld, LK.SGML_ERR_ERRNO, Int(errno), "f.x", "open")
        @test _sgd_exception(ld) ==
            "error(" * formal * ",context(_,'" * Libc.strerror(errno) * "'))"
    end
end

@testset "S13DIVSGML: the source of a message is the location's name, a file or an entity" begin
    gd = LK.PL_global_data{_SGD}()
    ld = LK.PL_local_data{_SGD}(gd)
    codes(s) = UInt32[UInt32(c) for c in s]
    # l->name is a union: on_error_ tests it before the type (sgml2pl.c, max_errors(0))
    for (type, field, text) in (
        (LK.IN_FILE, :name_file, "'f.x'"), (LK.IN_ENTITY, :name_entity, "'e.x'"),
        (LK.IN_NONE, :none, "")
    )
        p = LK.new_dtd_parser(LK.parser_data{_SGD}, nothing)
        pd = LK.new_parser_data(gd, ld, p)
        pd.max_errors = 0
        p.startloc.type = type
        field === :none || setfield!(p.startloc, field, codes(text[2:(end - 1)]))
        p.startloc.line = 4
        p.startloc.linepos = 5
        p.startloc.charpos = 6
        e = LK.dtd_error()
        e.severity = LK.ERS_ERROR
        e.plain_message = codes("bad")
        @test !LK.on_error_(p, e)
        @test pd.errors == 1
        @test _sgd_exception(ld) == (
            if field === :none
                "error(syntax_error(bad),_)"
            else
                "error(syntax_error(bad),file(" * text * ",4,5,6))"
            end
        )
        LK.free_dtd_parser(p)
    end
end

@testset "S13DIVSGML2: load_sgml_file_to_charp reads the size that fstat gives" begin
    codes(s) = UInt32[UInt32(c) for c in s]
    # util.c's own answers, read from the C (no predicate gives the buffer)
    mktempdir() do dir
        f = joinpath(dir, "e.txt")
        write(f, "a\nb\r\n\xe9\n")
        # LF gets a CR where none is before it; the last LF goes; a byte above 0x7f is a negative `char`
        want = vcat(codes("a\r\nb\r\n"), 0xffffffe9, codes("\r"))
        @test LK.load_sgml_file_to_charp(codes(f), true) == (vcat(want, UInt32[0, 0]), 8)
        @test LK.load_sgml_file_to_charp(codes(f), false) == (vcat(want, UInt32[10, 0]), 9)
        write(f, "")
        @test LK.load_sgml_file_to_charp(codes(f), true) == (UInt32[0], 0)
        @test LK.load_sgml_file_to_charp(codes(joinpath(dir, "none")), true) === nothing
    end
    # a file whose size is 0 though it has text: nothing is read
    if isfile("/proc/version")
        @test !isempty(read("/proc/version")) && filesize("/proc/version") == 0
        @test LK.load_sgml_file_to_charp(codes("/proc/version"), true) == (UInt32[0], 0)
    end
end
