# ORIGINAL: LK-ONLY — the deadline options of THR-T5 (OPT_DOUBLE in PL_scan_options, timeout_options, process_deadline_options). Expected values are written by hand from swipl-devel 18168e62's pl-option.c and pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 through thread_get_message/3 on an empty message queue (its third argument is scanned by process_deadline_options): `[timeout(a)]`, `[deadline(a)]`, `[timeout=a]`, `[timeout(0.5), timeout(a)]` raise `type_error(float, a)`; `[timeout("1")]` raises `type_error(float, "1")`; `[timeout(_)]`, `[timeout=_]`, `[timeout(0), signals(_)]` and an unbound option list raise `instantiation_error`; `[timeout]`, `[deadline]`, `[signals]` and `[timeout(0), signals]` raise `type_error(option, Name)`; `[1]` raises `type_error(option, 1)`, `[1=2]` `type_error(option, 1=2)`, `[f(1,2)]` `type_error(option, f(1,2))`; `foo` raises `type_error(list, foo)` and `[timeout(0)|foo]` too; `[timeout(0), signals(x)]` raises `domain_error(signal_option, x)`, so do `signals(0.0)`, `signals(-0.0)`, `signals(-1.0)` and `signals(f(x))`; `[deadline(0), signals(x)]` and `[timeout(-1), signals(x)]` raise the same (the signals option is read before the deadline test); `[timeout(a), deadline(b)]` raises for `a` and `[deadline(b), timeout(a)]` for `b` (the list is scanned in order); `[timeout(-1)]`, `[timeout(-0.5)]`, `[deadline(0)]`, `[deadline(1.0)]` and `[deadline(0), timeout(5)]` fail without an exception (a negative timeout, a deadline in the past); `timeout(0)`, `timeout(0.0)`, `timeout(1r2)`, `timeout=0`, `signals(true|false|on|1|0|2|0.5)`, an unknown `foo(1)`, `foo=bar` and a bare unknown `bar` give no error. The deadline value itself, the retry interval and the clock are fields no Prolog goal reads, so those rows are hand-written.
# allow-new-artifact: THR-T5, the test of the deadline options (design row R11 (b) of evidence/THREADS-SCOPE/core_design.md)
# test/core_lang/test_thr_t5_class_a_swipl.jl — what THR-T5 added, checked on the code (pin 18168e62):
#   * the `OPT_DOUBLE` branch of `get_optval` (pl-option.c:115-120): the float of `PL_get_float_ex`, an integer or a rational converted, any other
#     term `type_error(float, T)`, an unbound term `instantiation_error`;
#   * `timeout_options` (pl-thread.c:5238-5243): `timeout` and `deadline` as `OPT_DOUBLE`, `signals` as `OPT_TERM`;
#   * `process_deadline_options` (pl-thread.c:5276-5345): the deadline is the earlier of `deadline` and `now + timeout`, `timeout(0)` is now, no option is no
#     deadline, a past deadline or a negative timeout fails, `signals(Bool or Secs)` is the retry interval, a bad one is `domain_error(signal_option, X)`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/os/pl-option.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# an engine with an open foreign frame
function _ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
# the terms of the option lists: `_c(:timeout, _f(5.0))` is `timeout(5.0)`, `_l(a, b)` the list `[a, b]`
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_a(name::Symbol) = _sym(name)
_i(n::Int) = lk_gnd(_P, n)
_f(x::Float64) = lk_gnd(_P, x)
_s(x::String) = lk_gnd(_P, x)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))
_l(xs::_P...; tail::_P = LK.mk_nil(_P)) =
    foldr((h, t) -> LK.mk_expr(_P, _P[_sym(Symbol("[|]")), h, t]), collect(xs); init = tail)

# a term reference holding the term `x`
function _ref(ld, x::_P)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end

# the formal part of the pending exception as texts (a symbol as its name, any other child as "<other>"), the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))                  # `instantiation_error` is an atom
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# `process_deadline_options` on the option list `opts`, with the clock read before and after
function _pdo(ld, opts::_P, want_retry::Bool = true)
    t = _ref(ld, opts)
    t0 = LK.get_current_timespec()
    r = LK.process_deadline_options(ld, t, want_retry)
    t1 = LK.get_current_timespec()
    return r, t0, t1
end

const _TOL = 1.0e-3                                 # the Float64 clock near 1.7e9 s holds 2.4e-7 s

@testset "THR-T5 r01: the OPT_DOUBLE branch of get_optval (pl-option.c:115-120)" begin
    ld = _ld()
    specs = (
        LK.PL_option_t(:d, LK.OPT_DOUBLE), LK.PL_option_t(:b, LK.OPT_BOOL), LK.PL_option_t(:n, LK.OPT_INT),
    )
    scan(opts) = LK.PL_scan_options(ld, _ref(ld, opts), 0, "x_option", specs)
    vals = scan(_l(_c(:d, _f(1.5)), _c(:b, _a(:true)), _c(:n, _i(3))))
    @test vals !== nothing && vals[1] === 1.5 && vals[2] === true && vals[3] === 3        # all three types in one table
    vals = scan(_l(_c(:d, _i(2))))                                                          # an integer is converted
    @test vals !== nothing && vals[1] === 2.0 && vals[2] === nothing && vals[3] === nothing
    vals = scan(_l(_c(:d, lk_gnd(_P, Rational{BigInt}(1, 2)))))                             # a rational is converted (swipl: timeout(1r2) is accepted)
    @test vals !== nothing && vals[1] === 0.5
    vals = scan(_l(_c(:(=), _a(:d), _f(2.5))))                                              # Name = Value
    @test vals !== nothing && vals[1] === 2.5
    vals = scan(_l(_c(:d, _f(-0.0))))
    @test vals !== nothing && vals[1] === -0.0                                              # the sign of zero is kept
    vals = scan(_l(_c(:d, _f(Inf))))
    @test vals !== nothing && vals[1] === Inf
    vals = scan(_l())                                                                       # no option: nothing
    @test vals !== nothing && all(v -> v === nothing, vals)
    vals = scan(_l(_c(:d, _f(1.0)), _c(:d, _f(2.0))))                                       # the last one wins
    @test vals !== nothing && vals[1] === 2.0
    @test LK.PL_exception(ld, 0) == 0
    # the type errors (swipl 10.1.20: thread_get_message(Q, _, [timeout(a)]) etc.)
    @test scan(_l(_c(:d, _a(:a)))) === nothing
    @test _formal(ld) == ["type_error", "float", "a"]
    @test scan(_l(_c(:d, _s("1")))) === nothing
    @test _formal(ld) == ["type_error", "float", "<other>"]                                 # the culprit is the string "1"
    @test scan(_l(_c(:d, _v()))) === nothing
    @test _formal(ld) == ["instantiation_error"]
    @test scan(_l(_c(:(=), _a(:d), _a(:a)))) === nothing
    @test _formal(ld) == ["type_error", "float", "a"]
    @test scan(_l(_c(:(=), _a(:d), _v()))) === nothing
    @test _formal(ld) == ["instantiation_error"]
    @test scan(_l(_c(:d, _f(1.0)), _c(:d, _a(:a)))) === nothing                              # the second one is read too
    @test _formal(ld) == ["type_error", "float", "a"]
    @test scan(_l(_a(:d))) === nothing                                                      # a bare Name is a Boolean only
    @test _formal(ld) == ["type_error", "option", "d"]
    @test scan(_l(_a(:b)))[2] === true                                                      # (the OPT_BOOL implicit true is unchanged)
    @test LK.PL_exception(ld, 0) == 0
end

@testset "THR-T5 r02: timeout_options (pl-thread.c:5238-5243)" begin
    @test length(LK.timeout_options) == 3
    @test [s.name for s in LK.timeout_options] == [:timeout, :deadline, :signals]
    @test [s.type for s in LK.timeout_options] == [LK.OPT_DOUBLE, LK.OPT_DOUBLE, LK.OPT_TERM]
    @test LK.DBL_MAX == 1.7976931348623157e308 && LK.DBL_MAX == floatmax(Float64)
end

@testset "THR-T5 r03: no option, no deadline (pl-thread.c:5290-5345)" begin
    ld = _ld()
    (ok, d, r), _, _ = _pdo(ld, _l())
    @test ok === true && d === nothing && r === nothing                                      # NULL, NULL: wait for ever
    (ok, d, r), _, _ = _pdo(ld, _l(), false)
    @test ok === true && d === nothing && r === nothing
    # an unknown option is ignored (swipl: foo(1), foo=bar and a bare bar give no error)
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:foo, _i(1)), _c(:(=), _a(:foo), _a(:bar)), _a(:bar)))
    @test ok === true && d === nothing && r === nothing
    @test LK.PL_exception(ld, 0) == 0
    # a timeout or a deadline that is DBL_MAX is the value of an option that was not given (upstream's sentinel; swipl waits for ever there, so this row is hand-written)
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:timeout, _f(LK.DBL_MAX)), _c(:deadline, _f(LK.DBL_MAX))))
    @test ok === true && d === nothing && r === nothing
end

@testset "THR-T5 r04: timeout (pl-thread.c:5322-5340)" begin
    ld = _ld()
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:timeout, _i(0))))                                    # timeout(0) is now: scan once
    @test ok === true && d isa Float64 && t0 - _TOL <= d <= t1 + _TOL && r === nothing
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:timeout, _f(0.0))))
    @test ok === true && d isa Float64 && t0 - _TOL <= d <= t1 + _TOL
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:(=), _a(:timeout), _i(0))))                          # timeout=0
    @test ok === true && d isa Float64 && t0 - _TOL <= d <= t1 + _TOL
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:timeout, _f(5.0))))                                  # now + timeout
    @test ok === true && d isa Float64 && t0 + 5.0 - _TOL <= d <= t1 + 5.0 + _TOL
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:timeout, _f(0.25))))
    @test ok === true && d isa Float64 && t0 + 0.25 - _TOL <= d <= t1 + 0.25 + _TOL
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:timeout, _i(2))))                                    # an integer timeout
    @test ok === true && d isa Float64 && t0 + 2.0 - _TOL <= d <= t1 + 2.0 + _TOL
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:timeout, _f(3.0)), _c(:timeout, _f(7.0))))           # the last one wins
    @test ok === true && d isa Float64 && t0 + 7.0 - _TOL <= d <= t1 + 7.0 + _TOL
    # a negative timeout fails, without an exception (swipl: timeout(-1) and timeout(-0.5) fail)
    for opts in (_l(_c(:timeout, _i(-1))), _l(_c(:timeout, _f(-0.5))))
        (ok, d, r), _, _ = _pdo(ld, opts)
        @test ok === false && d === nothing && r === nothing
        @test LK.PL_exception(ld, 0) == 0
    end
end

@testset "THR-T5 r05: deadline and the earlier of both (pl-thread.c:5310-5340)" begin
    ld = _ld()
    now = LK.get_current_timespec()
    dl = now + 1000.0
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:deadline, _f(dl))))                                    # a deadline in the future is the deadline
    @test ok === true && d === LK.timespec_set_dbl(dl) && r === nothing
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:deadline, _f(dl)), _c(:timeout, _f(5.0))))             # the timeout is earlier
    @test ok === true && d isa Float64 && now + 5.0 - _TOL <= d <= now + 5.0 + 1.0
    @test d < LK.timespec_set_dbl(dl)
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:timeout, _f(5.0)), _c(:deadline, _f(dl))))             # in either order
    @test ok === true && d isa Float64 && d < LK.timespec_set_dbl(dl)
    dl2 = now + 3.0
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:deadline, _f(dl2)), _c(:timeout, _f(1000.0))))         # the deadline is earlier
    @test ok === true && d === LK.timespec_set_dbl(dl2)
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:deadline, _f(dl2)), _c(:timeout, _i(0))))              # timeout(0) is now, before the deadline
    @test ok === true && d isa Float64 && d < LK.timespec_set_dbl(dl2) - 1.0
    # a deadline in the past fails, without an exception (swipl: deadline(0), deadline(1.0), [deadline(0), timeout(5)] fail)
    for opts in (_l(_c(:deadline, _i(0))), _l(_c(:deadline, _f(1.0))),
                 _l(_c(:deadline, _i(0)), _c(:timeout, _i(5))), _l(_c(:deadline, _f(now - 5.0))))
        (ok, d, r), _, _ = _pdo(ld, opts)
        @test ok === false && d === nothing && r === nothing
        @test LK.PL_exception(ld, 0) == 0
    end
    # a past deadline and a negative timeout: fails either way
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:deadline, _f(dl)), _c(:timeout, _i(-1))))
    @test ok === false
end

@testset "THR-T5 r06: signals (pl-thread.c:5296-5308)" begin
    ld = _ld()
    # the retry interval: true is NULL, false is RETRY_BLOCK, a positive number is that many seconds (hand-written: swipl does not show the interval)
    for (opt, want) in ((_a(:true), nothing), (_a(:on), nothing), (_i(1), nothing),
                         (_a(:false), LK.RETRY_BLOCK), (_a(:off), LK.RETRY_BLOCK), (_i(0), LK.RETRY_BLOCK),
                         (_f(0.5), 0.5), (_i(2), 2.0))
        (ok, d, r), _, _ = _pdo(ld, _l(_c(:timeout, _i(0)), _c(:signals, opt)))
        @test ok === true && d isa Float64 && r === want
    end
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:signals, _a(:false))))                                  # signals alone: no deadline, a retry
    @test ok === true && d === nothing && r === LK.RETRY_BLOCK
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:(=), _a(:signals), _f(0.5))))
    @test ok === true && d === nothing && r === 0.5
    # a bad value: domain_error(signal_option, X) (swipl: signals(x), 0.0, -0.0, -1.0, f(x)); an unbound one is an instantiation error
    for (opt, formal) in ((_a(:x), ["domain_error", "signal_option", "x"]),
                           (_f(0.0), ["domain_error", "signal_option", "<other>"]),
                           (_f(-0.0), ["domain_error", "signal_option", "<other>"]),
                           (_f(-1.0), ["domain_error", "signal_option", "<other>"]),
                           (_c(:f, _a(:x)), ["domain_error", "signal_option", "<other>"]),
                           (_v(), ["instantiation_error"]))
        (ok, d, r), _, _ = _pdo(ld, _l(_c(:timeout, _i(0)), _c(:signals, opt)))
        @test ok === false && d === nothing && r === nothing
        @test _formal(ld) == formal
    end
    # the signals option is read before the deadline test: its error wins over a failure (swipl: [deadline(0), signals(x)] and [timeout(-1), signals(x)])
    for opts in (_l(_c(:deadline, _i(0)), _c(:signals, _a(:x))), _l(_c(:timeout, _i(-1)), _c(:signals, _a(:x))))
        (ok, d, r), _, _ = _pdo(ld, opts)
        @test ok === false
        @test _formal(ld) == ["domain_error", "signal_option", "x"]
    end
    # a bare `signals` is no Boolean: type_error(option, signals) (swipl: [timeout(0), signals])
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:timeout, _i(0)), _a(:signals)))
    @test ok === false && _formal(ld) == ["type_error", "option", "signals"]
    # `rs == NULL` (thread_wait/2): the signals option is not read, a bad value is no error (hand-written: upstream's `if ( rs )`)
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:timeout, _i(0)), _c(:signals, _a(:x))), false)
    @test ok === true && d isa Float64 && r === nothing && LK.PL_exception(ld, 0) == 0
    (ok, d, r), _, _ = _pdo(ld, _l(_c(:signals, _f(0.5))), false)
    @test ok === true && d === nothing && r === nothing
end

@testset "THR-T5 r07: bad options and bad lists (pl-option.c:vscan_options)" begin
    ld = _ld()
    # every error of the scan, in the order of the list (swipl 10.1.20: thread_get_message(Q, _, Opts))
    cases = (
        (_l(_c(:timeout, _a(:a))), ["type_error", "float", "a"]),
        (_l(_c(:deadline, _a(:a))), ["type_error", "float", "a"]),
        (_l(_c(:timeout, _s("1"))), ["type_error", "float", "<other>"]),
        (_l(_c(:timeout, _v())), ["instantiation_error"]),
        (_l(_c(:(=), _a(:timeout), _a(:a))), ["type_error", "float", "a"]),
        (_l(_c(:(=), _a(:timeout), _v())), ["instantiation_error"]),
        (_l(_c(:timeout, _f(0.5)), _c(:timeout, _a(:a))), ["type_error", "float", "a"]),
        (_l(_c(:timeout, _a(:a)), _c(:timeout, _i(0))), ["type_error", "float", "a"]),
        (_l(_c(:timeout, _a(:a)), _c(:deadline, _a(:b))), ["type_error", "float", "a"]),          # the first bad one
        (_l(_c(:deadline, _a(:b)), _c(:timeout, _a(:a))), ["type_error", "float", "b"]),
        (_l(_a(:timeout)), ["type_error", "option", "timeout"]),                                  # a bare name is a Boolean only
        (_l(_a(:deadline)), ["type_error", "option", "deadline"]),
        (_l(_a(:signals)), ["type_error", "option", "signals"]),
        (_l(_i(1)), ["type_error", "option", "<other>"]),
        (_l(_c(:(=), _i(1), _i(2))), ["type_error", "option", "<other>"]),
        (_l(_c(:f, _i(1), _i(2))), ["type_error", "option", "<other>"]),
        (_l(_c(:timeout, _i(0)), _c(:f, _i(1), _i(2))), ["type_error", "option", "<other>"]),
        (_a(:foo), ["type_error", "list", "foo"]),
        (_l(_c(:timeout, _i(0)); tail = _a(:foo)), ["type_error", "list", "foo"]),                 # the culprit is the rest of the list
        (_l(_c(:timeout, _i(0)); tail = _v()), ["instantiation_error"]),
        (_v(), ["instantiation_error"]),
    )
    for (opts, formal) in cases
        (ok, d, r), _, _ = _pdo(ld, opts)
        @test ok === false && d === nothing && r === nothing
        @test _formal(ld) == formal
    end
    # an unknown option next to a good one is ignored (swipl: [foo=bar, timeout(0)] fails the empty queue: a deadline of now)
    (ok, d, r), t0, t1 = _pdo(ld, _l(_c(:(=), _a(:foo), _a(:bar)), _c(:timeout, _i(0))))
    @test ok === true && d isa Float64 && t0 - _TOL <= d <= t1 + _TOL
    @test LK.PL_exception(ld, 0) == 0
end
