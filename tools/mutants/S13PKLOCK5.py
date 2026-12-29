"""Mutants of S13PKLOCK5 (where the locked regions of the core begin and end, compared with the C)."""

T = "test/core_lang/test_s13pklock5_wb.jl"
ZIP = [T, "test/core_lang/test_zip1.jl", "test/core_lang/test_zip1_swipl.jl"]
TARGETS = sorted(set(ZIP))

MUTANTS = [
    dict(id="S13PKLOCK5-Z1 zipper_goto/2 keeps the zipper when it ends in an error (KILL the given back row)", file="src/pl-zip.jl", targets=ZIP,
         old="            \"zipper_goto/2: rc=\", rc, \" file(\", String(copy(name)), \")\\n\"\n        )\n        zrelease(z)                                     # the C ends the process here, and with it the lock\n",
         new="            \"zipper_goto/2: rc=\", rc, \" file(\", String(copy(name)), \")\\n\"\n        )\n"),
]
