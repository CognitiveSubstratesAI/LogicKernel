# S13CIFIX26's mutant list: the packages that need another program or library.
W = "test/library/test_s13janus11_wb.jl"
P = "test/library/test_s13plt_janus.jl"
TARGETS = [W, P]

I = "packages/swipy/janus_init.jl"
R = "packages/swipy/janus_run.jl"

MUTANTS = [
    dict(id="S13CIFIX26-1 a call back from Python reaches the database that started Python (KILL callback)",
         file=I, targets=[W],
         old="    _py_serve_database!(ld)\n", new="    # no change of database\n"),
    dict(id="S13CIFIX26-2 an ended interpreter's Fraction is kept (KILL forgotten)",
         file=R, targets=[W],
         old="    _func_Fraction_cache[] = PyObjectPtr(C_NULL)        # janus.c:659\n", new=""),
    dict(id="S13CIFIX26-3 the references queued for an ended interpreter are kept (KILL forgotten)",
         file=R, targets=[W],
         old="        empty!(janus_statics.delayed)\n", new="        nothing\n"),
]
