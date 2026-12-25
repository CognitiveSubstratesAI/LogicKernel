# ORIGINAL: (S13CPPX) packages/cpp/test_ffi.pl, unchanged, one row per test unit, against the predicates of
# packages/cpp/test_ffi.jl. Upstream's test passes every unit (its blocked tests are skipped), so each row is one
# answer. No unit of test_ffi.pl depends on C++: the plugin is C. NOT RUN when written (edit-only step).
# not run in CI: packages/cpp/test_cpp.pl: missing tool: the test-only plugin foreign(test_cpp), no static extension of this tree

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _CX_PL = normpath(joinpath(@__DIR__, "..", "..", "packages", "cpp", "test_ffi.pl"))
const _CX_UNITS = ("ffi", "wchar", "scan", "call", "arg_values", "list_slice")

"The number of answers of `user:Goal`."
function _cx_count(ld, goal)::Int
    q = LK.mk_expr(_CX, _CX[lk_sym(_CX, Symbol(":")), lk_sym(_CX, :user), goal])
    n = 0
    for _ in LK.query_answers(ld, q)
        n += 1
    end
    return n
end

_cx_goal(name::Symbol, args...) =
    LK.mk_expr(_CX, _CX[lk_sym(_CX, name), args...])

@testset "packages/cpp test_ffi.pl [$(nameof(_CX))]" begin
    # the list above is the file's own
    @test Tuple(
        m.captures[1] for
        m in eachmatch(r"^:- begin_tests\((\w+)\)\."m, read(_CX_PL, String))
    ) ==
        _CX_UNITS
    gd = LK.PL_global_data{_CX}()
    ld = LK.PL_local_data{_CX}(gd)
    st, ball = LK.load_file!(gd, ld, _CX_PL)
    @test st === :ok && ball === nothing
    for unit in _CX_UNITS
        run = _cx_goal(:run_tests, lk_sym(_CX, Symbol(unit)))       # the file is a module: `user` has no run_tests/1
        run = LK.mk_expr(_CX, _CX[lk_sym(_CX, Symbol(":")), lk_sym(_CX, :plunit), run])
        ok = _cx_count(ld, run) == 1
        ok || println("unit failed: ", unit)
        @test ok
    end
    # range_ffialloc/3: its answers, and a cut that drops the allocated context
    r = LK.mk_expr(
        _CX,
        _CX[
            lk_sym(_CX, Symbol(":")), lk_sym(_CX, :test_ffi),
            _cx_goal(
                :range_ffialloc,
                lk_gnd(_CX, Int64(1)),
                lk_gnd(_CX, Int64(9)),
                lk_var(_CX, UInt64(1))
            )
        ]
    )
    @test _cx_count(ld, r) == 8
    @test _cx_count(ld, _cx_goal(:once, r)) == 1
end

"The number of answers of `test_ffi:query_rc_status_str(Rc, Flags, Bool, S), atom_string(Text, S)`."
function _cx_rc(ld, rc::Int, flags::Int, bool::Bool, text::String)::Int
    s = lk_var(_CX, UInt64(1))
    q = LK.mk_expr(
        _CX,
        _CX[
            lk_sym(_CX, Symbol(":")), lk_sym(_CX, :test_ffi),
            _cx_goal(
                :query_rc_status_str,
                lk_gnd(_CX, Int64(rc)),
                lk_gnd(_CX, Int64(flags)),
                lk_sym(_CX, Symbol(string(bool))),
                s
            )
        ]
    )
    return _cx_count(
        ld, _cx_goal(Symbol(","), q, _cx_goal(:atom_string, lk_sym(_CX, Symbol(text)), s))
    )
end

# S13REST1: the four predicates no unit of test_ffi.pl calls. The values are read from test_ffi.c (301-331, 396-411, 602-634): the installed
# swipl has no test_ffi plugin to ask.
@testset "packages/cpp test_ffi.c: query_rc_status_str/4, int_info_ffi/5, sdprintf/1 [$(nameof(_CX))]" begin
    gd = LK.PL_global_data{_CX}()
    ld = LK.PL_local_data{_CX}(gd)
    st, ball = LK.load_file!(gd, ld, _CX_PL)
    @test st === :ok && ball === nothing
    ext = Int(LK.PL_Q_EXT_STATUS)
    for (rc, flags, bool, text) in (
        (-1, ext, false, "exception"), (0, ext, false, "false"), (1, ext, true, "true"),
        (2, ext, true, "last"), (255, ext, true, "yield"), (7, ext, false, "???"),
        (0, 0, false, "FALSE"), (2, 0, true, "TRUE"), (-1, 0, true, "TRUE")
    )
        @test _cx_rc(ld, rc, flags, bool, text) == 1
        @test _cx_rc(ld, rc, flags, !bool, text) == 0
    end
    info(a, b, c) = LK.mk_expr(
        _CX,
        _CX[
            lk_sym(_CX, :int_info),
            lk_sym(_CX, :n),
            lk_gnd(_CX, Int64(a)),
            lk_gnd(_CX, Int64(b)),
            lk_gnd(_CX, Int64(c))
        ]
    )
    call(t) = LK.mk_expr(
        _CX,
        _CX[
            lk_sym(_CX, Symbol(":")), lk_sym(_CX, :test_ffi),
            _cx_goal(
                :int_info_ffi,
                lk_sym(_CX, :n),
                lk_gnd(_CX, Int64(1)),
                lk_gnd(_CX, Int64(-2)),
                lk_gnd(_CX, Int64(3)),
                t
            )
        ]
    )
    @test _cx_count(ld, call(info(1, -2, 3))) == 1
    @test _cx_count(ld, call(info(1, 3, -2))) == 0
    for p in (:sdprintf, :sdprintfnl)
        q = LK.mk_expr(
            _CX,
            _CX[
                lk_sym(_CX, Symbol(":")),
                lk_sym(_CX, :test_ffi),
                _cx_goal(p, lk_sym(_CX, :s13rest1))
            ]
        )
        @test _cx_count(ld, q) == 1
    end
end

# SWI-cpp2.h: PlAtom(std::wstring) holds PL_new_atom_wchars' reference as PlAtom(std::string) PL_new_atom_mbchars'; PlFunctor(name, arity)
# drops it after PL_new_functor, so the functor's own reference on its name stays
@testset "packages/cpp SWI-cpp2.h: PlAtom has a reference, PlFunctor gives it back [$(nameof(_CX))]" begin
    ld = LK.PL_local_data{_CX}(LK.PL_global_data{_CX}())
    refs(s) = LK.ATOM_REF_COUNT((@atomic LK.atomValue(
        ld.atoms, LK._atom_word!(ld, lk_sym(_CX, Symbol(s)))).references))
    wide(s) = UInt32[UInt32(c) for c in s]
    for name in ("sem6atom", "\u4e16\u754c")
        for text in (name, wide(name))
            before = refs(name)
            LK.PlAtom(ld, text, (text isa String ? (LK.REP_UTF8 % UInt32,) : ())...)
            @test refs(name) == before + 1
        end
    end
    for name in ("sem6functor", "\u754c\u4e16")
        f = LK.PlFunctor(ld, name, 2)
        before = refs(name)
        @test before >= 1
        for _ in 1:3
            @test LK.PlFunctor(ld, wide(name), 2) == f
        end
        @test refs(name) == before
    end
end
