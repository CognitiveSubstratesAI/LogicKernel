# ORIGINAL: S13CPPX's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CPPX.py — the mutation battery of packages/cpp/test_ffi.jl. Format: tools/mutate_drive.py's. NOT RUN when
# written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cppx_ffi.jl"]
TARGETS = T
F = "packages/cpp/test_ffi.jl"

MUTANTS = [
    dict(id="CPPX-R1 range_ffi retries the same number", file=F, targets=T,
         old="return PL_retry(result + 1)", new="return PL_retry(result)"),
    dict(id="CPPX-R2 the allocated state does not advance", file=F, targets=T,
         old="unsafe_store!(ctxt, v)", new="unsafe_store!(ctxt, test_ffi_range_ctxt(v.i - 1, v.high))"),
    dict(id="CPPX-W1 the wide length is off", file=F, targets=T,
         old="view(chars, 1:len))              # %Ws", new="view(chars, 1:len - 1))          # %Ws"),
    dict(id="CPPX-Q1 the leading comma stays", file=F, targets=T,
         old="codeunits(str[2:end])", new="codeunits(str)"),
    dict(id="CPPX-C1 the exception stays pending", file=F, targets=T,
         old="        PL_clear_exception(ld)\n", new=""),
    dict(id="CPPX-E1 environ is built backwards", file=F, targets=T,
         old="length(test_ffi_environ):-1:1", new="1:length(test_ffi_environ)"),
    dict(id="CPPX-A1 count 0 rows", file=F, targets=T,
         old="for i in 1:count\n", new="for i in 1:count - 1\n"),
    dict(id="CPPX-S1 throw does not raise", file=F, targets=T,
         old='_dl_atom_is(T, a, :throw) && return PL_domain_error(ld, "no_throw", elem)',
         new='_dl_atom_is(T, a, :throw) && return false'),
    dict(id="CPPX-I1 the extension has another name", file="src/pl-load.jl", targets=T,
         old='("test_ffi", install_test_ffi)', new='("test_ffj", install_test_ffi)'),
]
