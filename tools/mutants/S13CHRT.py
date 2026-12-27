# ORIGINAL: S13CHRT's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CHRT.py — the term raised for a library no static extension names (src/pl-load.jl; audit D-1637).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/files/test_filesex_swipl.jl", "test/library/test_s13chr_support.jl"]
TARGETS = T
F = "src/pl-load.jl"

MUTANTS = [
    dict(id="CHRT-1 the old term is back", file=F, targets=T,
         old='''    PL_shared_object_op_error(
        ld, :open,''',
         new='''    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :foreign_extension), A1)
    false && PL_shared_object_op_error(
        ld, :open,'''),
    dict(id="CHRT-2 the context is the static route's own predicate", file=F, targets=T,
         old='osf === nothing ? nothing : osf.definition', new='nothing'),
    dict(id="CHRT-3 the message does not name the library", file=F, targets=T,
         old='text_string(txt) * ": cannot open shared object file: No such file or directory",',
         new='"cannot open shared object file: No such file or directory",'),
    dict(id="CHRT-4 the action is not open", file=F, targets=T,
         old='''ld, :open,
        text_string(txt)''', new='''ld, :close,
        text_string(txt)'''),
]
