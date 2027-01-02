# S13XRED6: the repairs of xpce found on the build of ed2515e21.
# test_interface.jl: what needs neither the reference nor SDL3 (the mutation runner has no SDL3: the rows are skipped)
TR = ["packages/xpce/test/test_s13xrows3.jl", "packages/xpce/test/test_interface.jl"]
TARGETS = TR

F = 'packages/xpce/src/itf/srcsink.jl'


def m(n, what, file, old, new, targets):
    return dict(id='S13XRED6-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m(1, 'a stream of unknown size is taken as one of size -1', F,
      's.s_size = size < 0 ? length(unknown) : size', 's.s_size = size', TR),
    m(2, 'an event id that is a number is refused', 'packages/xpce/src/gra/graphical.jl',
      'function generateEventGraphical(gr::Graphical, name::EventId)::status',
      'function generateEventGraphical(gr::Graphical, name::Name)::status', TR),
    m(3, "Julia's cbrt() in place of the C library's", 'packages/xpce/src/h/kernel.jl',
      'c_cbrt(x::Real)::Float64 = ccall((:cbrt, LIBM), Float64, (Float64,), x)',
      'c_cbrt(x::Real)::Float64 = cbrt(Float64(x))', TR),
]
