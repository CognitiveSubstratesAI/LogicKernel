# ORIGINAL: S13SA1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13SA1.py - the type repairs of the static analysis: the closure of WITH_CLASS in putchar_dtd_parser (packages/sgml/parser.jl),
# the exception a callback of DDEML is left with (src/pl-dde-win.jl), the member of the union a value holds (packages/cpp/test_ffi.jl).
# The repairs change no answer, so each mutant breaks the repaired line itself. NOT RUN when written: every kill claim is UNVERIFIED.
SGML = ["test/library/test_s13sgmltool_sgml.jl"]
DDE = ["test/core_lang/test_plat1.jl"]
FFI = ["test/library/test_s13cppx_ffi.jl"]
TARGETS = SGML + DDE + FFI
DW = "src/pl-dde-win.jl"

MUTANTS = [
    dict(id="SA1-S1 the declaration of a tag that ends in / is not processed", file="packages/sgml/parser.jl", targets=SGML,
         old="process_declaration(p, (p.buffer::icharbuf).data)", new="true"),
    dict(id="SA1-D1 the exception of the callback is lost", file=DW, targets=DDE,
         old="        api.failure = dde_callback_error(current_exceptions())\n", new=""),
    dict(id="SA1-D2 the exception is thrown by every later predicate", file=DW, targets=DDE,
         old="        st.api.failure = nothing\n", new=""),
    dict(id="SA1-F1 every value is the first one", file="packages/cpp/test_ffi.jl", targets=FFI,
         old="type, value, len = v[i]", new="type, value, len = v[1]"),
]
