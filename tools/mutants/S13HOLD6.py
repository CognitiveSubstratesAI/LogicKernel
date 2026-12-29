# ORIGINAL: S13HOLD6's mutant list - no swipl-devel counterpart.
# tools/mutants/S13HOLD6.py - what blobs, supervisors and walks hold and give back (at af9e2e7e). Format: tools/mutate_drive.py's.
# KILL names the testset. Nothing was run when it was written.
B1 = "test/core_lang/test_s13b1a_wb.jl"
LOC = ["test/core_text/test_locale_swipl.jl", "test/core_text/test_locale_stream_swipl.jl", "test/core_text/test_smallgap1.jl"]
TARGETS = [B1] + LOC
LO = "src/os/pl-locale.jl"


def m(i, file, old, new, targets=None):
    return dict(id="S13HOLD6-" + i, file=file, targets=targets or TARGETS, old=old, new=new)


MUTANTS = [
    m("locale-slot-kept (KILL released: a locale: the slot)", LO, "        refs[l.serial] = nothing\n", ""),
    m("locale-table-not-recorded (KILL released: a locale: the slot)", LO, "                l.refs = refs\n", ""),
    m("stream-locale-not-freed (KILL a locale whose last reference is a stream's: replaced)", LO,
      "    if l !== nothing && l.symbol === nothing && l.alias === nothing\n        free_locale(l)\n", "    if false\n        free_locale(l)\n"),
    m("closed-stream-keeps-its-locale (KILL a locale whose last reference is a stream's: closed by an engine)", "src/os/pl-stream.jl",
      "        Base.invokelatest(free_stream_locale, ld, old) ", "        nothing "),
]
