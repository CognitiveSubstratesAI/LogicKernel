# ORIGINAL: ZIP1D's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/ZIP1D.py - the mutation battery of ZIP1's zipper registry (src/pl-zip.jl `zipper_of_word`, and the 3-argument `unify_zipper`
# that numbers a zipper by its place in `gd.zippers`; S13Y). It is a file of its own because tools/mutants/ZIP1.py holds 256 rows, the
# matrix limit of mutate_ci.py. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# KILL names the testsets of test/core_lang/test_zip1_swipl.jl EXPECTED to fail: nothing was compiled or run, the verdicts are the
# battery's. Every `old` was counted to occur exactly once in src/pl-zip.jl (python3 -I, S13AA).
# TARGETS (audit D-0238): the registry is read by `get_zipper` (every predicate of pl-zip.c that takes a zipper) and written by the 3-argument
# `unify_zipper` (zip_open_stream/3, `zacquire`, `zunlock`); test/core_lang/test_zip1_swipl.jl is the one test file that calls them
# (test_zipb_blob.jl calls the 5-argument `unify_zipper` over a registry of its own, test_zip2_ioapi.jl no zipper function of the registry).
T = ["test/core_lang/test_zip1_swipl.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-zip.jl"
MUTANTS = [
    dict(id="ZIP1D-1 a blob of type zipper is no zipper, any other blob is (KILL the get_zipper testset: a numbered zipper is found)", file=P, targets=T,
         old="at.type === zipper_blob || return nothing",
         new="at.type === zipper_blob && return nothing"),
    dict(id="ZIP1D-2 the number of a zipper starts at 2: the first zipper is found by none (KILL the get_zipper testset, kw rows)", file=P, targets=T,
         old="(1 <= serial <= length(gd.zippers)) || return nothing",
         new="(2 <= serial <= length(gd.zippers)) || return nothing"),
    dict(id="ZIP1D-3 a number one past the table is taken for a zipper: an index error instead of type_error (KILL the get_zipper testset: slot 3 of two)", file=P, targets=T,
         old="(1 <= serial <= length(gd.zippers)) || return nothing",
         new="(1 <= serial <= length(gd.zippers) + 1) || return nothing"),
    dict(id="ZIP1D-4 every number finds the first zipper (KILL the get_zipper testset: the second zipper)", file=P, targets=T,
         old="return gd.zippers[Int(serial)]::zipper",
         new="return gd.zippers[1]::zipper"),
    dict(id="ZIP1D-5 the next zipper number is one too many (KILL the get_zipper testset: z.serial == 1)", file=P, targets=T,
         old="        gd.zip_serial = length(gd.zippers)\n",
         new="        gd.zip_serial = length(gd.zippers) + 1\n"),
    dict(id="ZIP1D-6 a new zipper is not put in gd.zippers (KILL the get_zipper testset: gd.zippers == [z]; the fields testset)", file=P, targets=T,
         old="        push!(gd.zippers, z)                    # the payload",
         new="        nothing                    # the payload"),
]
