# Mutants of the repairs of S13JANREC: the stack check of library(janus)' conversions, and the GIL after a Julia exception.
W = "test/library/test_s13janus11_wb.jl"
P = "test/library/test_s13plt_janus.jl"
X = "test/library/test_s13plt_xsb_janus.jl"
TARGETS = [W, P, X]

U = "packages/swipy/janus_unify.jl"
I = "packages/swipy/janus_init.jl"
R = "packages/swipy/janus_run.jl"

MUTANTS = [
    dict(id="JANREC-1 a conversion does not look at the stack", file=U, targets=TARGETS,
         old="    if stack_avail(ld) < C_STACK_MIN\n        exc = ", new="    if false\n        exc = "),
    dict(id="JANREC-2 a Julia exception leaves the GIL taken", file=I, targets=[W],
         old="        e isa ProcessEnded || py_gil_release(state)\n        rethrow()", new="        rethrow()"),
    dict(id="JANREC-3 py_iter leaves the GIL taken after a Julia exception", file=R, targets=[W],
         old="        gil_state === nothing || e isa ProcessEnded || py_gil_release(gil_state)\n", new=""),
]
