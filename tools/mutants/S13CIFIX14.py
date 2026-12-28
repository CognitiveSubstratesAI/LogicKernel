# ORIGINAL: S13CIFIX14's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX14.py: the source repairs of the step S13CIFIX14 (red rows of the third CI run of the joined tree: test/db, test/files,
# test/foreign, test/library). Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
WB = "test/foreign/test_s13cifix14_wb.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
READ = [WB, "test/library/test_s13ex3_swipl.jl", "test/core_text/test_read_positions_swipl.jl"]
RET = [WB, "test/files/test_s13divstr_redirect_swipl.jl", "test/files/test_s13divstr11_swipl.jl"]
TAB = ["test/library/test_s13tab_swipl.jl", "test/library/test_s13ex3_swipl.jl", "test/library/test_s13pkgload_swipl.jl"]
ARCH = ["test/library/test_s13arch_swipl.jl", "test/library/test_s13pkgload_swipl.jl"]
DL = [WB, "test/db/test_loadgap1_swipl.jl"]
TARGETS = [*dict.fromkeys([*READ, *RET, *TAB, *ARCH, *DL, *ROWS])]

MUTANTS = [
    dict(id="S13CIFIX14-1 _position_list: no room made (KILL the positions of a long term have room for their references)",
         file="src/pl-read.jl", targets=ROWS,
         old="    l = PL_new_term_ref(ld)\n    l == 0 && return 0\n    PL_put_nil(ld, l)\n    for i in N:-1:1",
         new="    l = new_term_ref(ld)\n    l == 0 && return 0\n    PL_put_nil(ld, l)\n    for i in N:-1:1"),
    dict(id="S13CIFIX14-2 _err_int: no room made (KILL a reference made at the end of the local stack grows it)",
         file="src/pl-error.jl", targets=[WB],
         old="    r = PL_new_term_ref(ld)\n    r == 0 && return 0\n    PL_put_int64(ld, r, i)",
         new="    r = new_term_ref(ld)\n    r == 0 && return 0\n    PL_put_int64(ld, r, i)"),
    dict(id="S13CIFIX14-3 error_foreign_return_code: the conversion of before (KILL the foreign return value -1 is reported as -1)",
         file="src/pl-wam.jl", targets=RET,
         old="PL_put_intptr(ld, ex, reinterpret(Int, rc))", new="PL_put_intptr(ld, ex, Int(rc))"),
    dict(id="S13CIFIX14-4 compare_strings/4 answers lt (KILL order tables and string comparison)",
         file="packages/table/order.jl", targets=TAB,
         old='        mk_sym(T, Symbol("<"))\n', new="        mk_sym(T, :lt)\n"),
    dict(id="S13CIFIX14-5 the archive names keep the padding byte (KILL library(archive)'s rows)",
         file="packages/archive/archive4pl.jl", targets=ARCH,
         old="    a === nothing && return nothing\n    return _term_atom_text(ld, a)\n",
         new="    a === nothing && return nothing\n    return String(copy(PL_atom_chars(ld, a)))\n"),
    dict(id="S13CIFIX14-6 PL_dlopen does not keep the message (KILL the message is there at the first dlerror)",
         file="src/pl-load.jl", targets=DL,
         old="        _dlerror_ready()\n        handle = ccall((:dlopen, LIBC)", new="        handle = ccall((:dlopen, LIBC)"),
]
