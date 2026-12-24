# ORIGINAL: S13SWEEP's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of S13SWEEP (packages/sweep/sweep.jl, the port of packages/sweep/sweep.c)."""

T = ["test/library/test_s13sweep.jl"]
TARGETS = T
F = "packages/sweep/sweep.jl"

MUTANTS = [
    dict(id="S13SWEEP-1 pop keeps the frame", file=F, targets=T,
         old='        sweep_state.env_stack = e.next\n',
         new=''),
    dict(id="S13SWEEP-2 atom untagged", file=F, targets=T,
         old='    return econs(eenv, _em_intern(eenv, "atom"), s)',
         new='    return s'),
    dict(id="S13SWEEP-3 compound drops last argument", file=F, targets=T,
         old='    for n in 1:arity\n        if !PL_get_arg',
         new='    for n in 1:(arity - 1)\n        if !PL_get_arg'),
    dict(id="S13SWEEP-4 nil is not put", file=F, targets=T,
         old='    _em_is_not_nil(env, v) || return Int(PL_put_nil(ld, t))',
         new='    _em_is_not_nil(env, v) || return -1'),
    dict(id="S13SWEEP-5 list tail not converted", file=F, targets=T,
         old='    r = value_to_term(ld, env, cdr, tail)\n',
         new='    r = Int(PL_put_nil(ld, tail))\n'),
    dict(id="S13SWEEP-6 string keeps nul", file=F, targets=T,
         old='Int(PL_STRING | REP_UTF8), length(buf) - 1, buf))',
         new='Int(PL_STRING | REP_UTF8), length(buf), buf))'),
    dict(id="S13SWEEP-7 last marked true", file=F, targets=T,
         old='        return econs(env, _em_intern(env, "!"), term_to_value(ld, env, e.output_term))',
         new='        return econs(env, et(env), term_to_value(ld, env, e.output_term))'),
    dict(id="S13SWEEP-8 reverse output slot", file=F, targets=T,
         old='output_term = a + (reverse ? 0 : 1)',
         new='output_term = a + 1'),
    dict(id="S13SWEEP-9 funcall in any thread", file=F, targets=T,
         old='    e = sweep_state.env_stack\n    if PL_thread_self(ld) != sweep_state.sweep_thread_id || e === nothing',
         new='    e = sweep_state.env_stack\n    if e === nothing'),
    dict(id="S13SWEEP-10 open channel any arity", file=F, targets=T,
         old='    nargs == 1 || return enil(env)',
         new='    nargs == 1 && return enil(env)'),
    dict(id="S13SWEEP-11 not initialised says t", file=F, targets=T,
         old='    ld === nothing && return enil(env)\n',
         new='    ld === nothing && return et(env)\n'),
]
