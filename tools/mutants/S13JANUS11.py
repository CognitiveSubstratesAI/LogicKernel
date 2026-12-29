# Mutants of library(janus) where it calls Python (S13JANUS11).
W = "test/library/test_s13janus11_wb.jl"
P = "test/library/test_s13plt_janus.jl"
X = "test/library/test_s13plt_xsb_janus.jl"
TARGETS = [W, P, X]

I = "packages/swipy/janus_init.jl"
U = "packages/swipy/janus_unify.jl"
C = "packages/swipy/janus_call.jl"
E = "packages/swipy/janus.jl"

MUTANTS = [
    dict(id="JANUS11-1 a record is not kept", file=I, targets=TARGETS,
         old="gd.janus_records[number] = rec", new="nothing"),
    dict(id="JANUS11-2 an erased record stays", file=I, targets=[W],
         old="return pop!(gd.janus_records, Int(v), nothing)",
         new="return get(gd.janus_records, Int(v), nothing)"),
    dict(id="JANUS11-3 a missing record unifies", file=I, targets=[W],
         old='rc =\n            tmp != 0 && rec !== nothing && PL_recorded(ld, rec, tmp) &&\n            PL_unify(ld, t, tmp)',
         new="rc = tmp != 0 && (rec === nothing || PL_recorded(ld, rec, tmp)) &&\n            PL_unify(ld, t, tmp)"),
    dict(id="JANUS11-4 the other thread resumes the saved state", file=I, targets=[W],
         old="use_gil = self != py_thread[] || Threads.threadid() != py_os_thread[]",
         new="use_gil = false"),
    dict(id="JANUS11-5 the wait for the GIL holds off the GC", file=I, targets=[W],
         old="gil = @ccall gc_safe = true $(api.PyGILState_Ensure)()::Cint",
         new="gil = @ccall gc_safe = false $(api.PyGILState_Ensure)()::Cint"),
    dict(id="JANUS11-6 the deprecation is said every time", file=C, targets=[W],
         old="said_deprecated_setattr[] = true\n", new="said_deprecated_setattr[] = false\n"),
    dict(id="JANUS11-7 an integer beyond int64 is taken as int64", file=U, targets=[W, P],
         old="overflow[] == 0 && return PL_unify_int64(ld, t, Int(v))",
         new="return PL_unify_int64(ld, t, Int(v))"),
    dict(id="JANUS11-8 a bool is inverted", file=U, targets=TARGETS,
         old='truth = ccall(py.PyLong_AsLong, Clong, (PyObjectPtr,), obj) != 0',
         new='truth = ccall(py.PyLong_AsLong, Clong, (PyObjectPtr,), obj) == 0'),
    dict(id="JANUS11-9 a sequence loses its last item", file=U, targets=TARGETS,
         old="for i in 0:(len - 1)\n        el = @ccall gc_safe = true $(py.PySequence_GetItem)",
         new="for i in 0:(len - 2)\n        el = @ccall gc_safe = true $(py.PySequence_GetItem)"),
    dict(id="JANUS11-10 the error is not python_error", file=E, targets=TARGETS,
         old="mk_sym(T, :python_error), 2), av) &&", new="mk_sym(T, :python_err), 2), av) &&"),
]
