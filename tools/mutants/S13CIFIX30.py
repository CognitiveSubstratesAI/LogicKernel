# S13CIFIX30's mutant list: packages that need another program or library (jpl, archive, zlib, odbc, cpp, clib).
J = "test/library/test_s13plt_jpl.jl"
C = "test/library/test_s13cppx_ffi.jl"
TARGETS = [J, C]

MUTANTS = [
    dict(id="S13CIFIX30-1 Term.putTerm gets the term holder in place of the object (KILL jref1, jref2)",
         file="packages/jpl/jpl_pool.jl", targets=[J],
         old="    args = UInt64[UInt64(UInt(jobj)), UInt64(UInt(termt))]\n",
         new="    args = UInt64[UInt64(UInt(termt)), UInt64(UInt(termt))]\n"),
    dict(id="S13CIFIX30-2 list_slice_ffi/6 compares terms with == (KILL under AltTerm: the unit list_slice)",
         file="packages/cpp/test_ffi.jl", targets=[C],
         old="            _dl_atom_is(T, a, :stop) && return false\n",
         new="            a == mk_sym(T, :stop) && return false\n"),
]
