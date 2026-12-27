# ORIGINAL: CLAATOM's mutant list (the class-A rows of pl-atom.c: is_volatile_atom, atom_space, `$atom_hashstat/2`, `$atom_references/2`, and is_identifier_text).
# tools/mutants/CLAATOM.py - the mutation battery of CLAATOM (swipl-devel 18168e62), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). The format is tools/mutate_drive.py's: `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `targets`, optional `equivalent`.
# The mutated code is the NEW code of `git diff a442a9c61..HEAD -- src/`: src/pl-atom.jl (is_volatile_atom, ATOM_STRUCT_SIZE,
# ATOM_POINTER_SIZE, atom_space), src/pl-fli.jl (pl_atom_hashstat, pl_atom_references2_va and the `$atom_references` row of
# PL_predicates_from_atom), src/pl-ext.jl (the `$atom_hashstat` row), src/pl-prims.jl (the `atom_space` key of swi_statistics),
# src/os/pl-text.jl (is_identifier_text). The rows that aim at each one are the CLAATOM testsets at the end of
# test/core_lang/test_atom_table.jl.
# TARGETS (D-0238): every test file that runs the mutated code, not only the step's own file: the boot-image file pins the count of
# foreign rows `system` lacks (a `$atom_hashstat`/`$atom_references` row mutated away moves it), test_sys_swipl runs
# `statistics(atom_space, _)`, test_atom_api_swipl reads the atom reference counts, test_atom_words and test_fli_cla_wb create
# atoms through the table and PL_new_atom_nchars (the layout `atom_space` walks).
# `equivalent` mutants are declared with the code reason; each must SURVIVE (a catch refutes the claim).
# The `old` strings were written BEFORE `tools/warm.sh fmt`: re-check them after it (mutate_drive.py refuses a string that does
# not occur exactly once).
TARGETS = [
    "test/core_lang/test_atom_table.jl",
    "test/db/test_boot_image_swipl.jl",
    "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/core_lang/test_atom_words.jl",
    "test/core_lang/test_fli_cla_wb.jl",
]
T = TARGETS
A = "src/pl-atom.jl"
L = "src/pl-fli.jl"
X = "src/pl-ext.jl"
P = "src/pl-prims.jl"
S = "src/os/pl-text.jl"
MUTANTS = [
    # ---- is_volatile_atom (src/pl-atom.jl), aimed by the testset "is_volatile_atom"
    dict(id="CLAATOM-1 is_volatile_atom: the first atom past the built-ins is no candidate (index > builtin)",
         file=A, targets=T,
         old='''    if index >= atoms.builtin
        p = fetchAtomArray(atoms, index)''',
         new='''    if index > atoms.builtin
        p = fetchAtomArray(atoms, index)'''),
    dict(id="CLAATOM-2 is_volatile_atom: only a built-in atom is a candidate (index < builtin)",
         file=A, targets=T,
         old='''    if index >= atoms.builtin
        p = fetchAtomArray(atoms, index)''',
         new='''    if index < atoms.builtin
        p = fetchAtomArray(atoms, index)'''),
    dict(id="CLAATOM-3 is_volatile_atom: the built-in test is dropped (a built-in with references 0 is volatile)",
         file=A, targets=T,
         old='''    if index >= atoms.builtin
        p = fetchAtomArray(atoms, index)''',
         new='''    if true
        p = fetchAtomArray(atoms, index)'''),
    dict(id="CLAATOM-4 is_volatile_atom: an atom with references is the candidate (references != 0)",
         file=A, targets=T,
         old='''        return (@atomic p.references) == 0
    end
    return false''',
         new='''        return (@atomic p.references) != 0
    end
    return false'''),
    dict(id="CLAATOM-5 is_volatile_atom: the state bits are masked off the word (ATOM_REF_COUNT), not compared whole",
         file=A, targets=T,
         old='''        return (@atomic p.references) == 0
    end
    return false''',
         new='''        return ATOM_REF_COUNT(@atomic p.references) == 0
    end
    return false'''),
    dict(id="CLAATOM-6 is_volatile_atom: a built-in atom is a candidate (the fall-through returns true)",
         file=A, targets=T,
         old='''        return (@atomic p.references) == 0
    end
    return false''',
         new='''        return (@atomic p.references) == 0
    end
    return true'''),
    dict(id="CLAATOM-7 is_volatile_atom: reads the atom before the one asked",
         file=A, targets=T,
         old='''        p = fetchAtomArray(atoms, index)
        return (@atomic p.references) == 0''',
         new='''        p = fetchAtomArray(atoms, index - 1)
        return (@atomic p.references) == 0'''),
    dict(id="CLAATOM-8 is_volatile_atom: reads the atom after the one asked",
         file=A, targets=T,
         old='''        p = fetchAtomArray(atoms, index)
        return (@atomic p.references) == 0''',
         new='''        p = fetchAtomArray(atoms, index + 1)
        return (@atomic p.references) == 0'''),
    # ---- ATOM_STRUCT_SIZE, ATOM_POINTER_SIZE, aimed by the testset "atom_space" (the two literals) and every atom_space equality
    dict(id="CLAATOM-9 ATOM_STRUCT_SIZE is 40 bytes",
         file=A, targets=T,
         old='''const ATOM_STRUCT_SIZE = 48''',
         new='''const ATOM_STRUCT_SIZE = 40'''),
    dict(id="CLAATOM-10 ATOM_POINTER_SIZE is 4 bytes",
         file=A, targets=T,
         old='''const ATOM_POINTER_SIZE = 8''',
         new='''const ATOM_POINTER_SIZE = 4'''),
    # ---- atom_space (src/pl-atom.jl), aimed by the testset "atom_space" (the formula written afresh in `_at_space`; the
    # probe atom, the invalid atom and the fill to highest 2048)
    dict(id="CLAATOM-11 atom_space: the array is sized by MSB, not by the doubled block (1 << MSB)",
         file=A, targets=T,
         old='''    array = (2 << MSB(@atomic atoms.highest)) * ATOM_STRUCT_SIZE''',
         new='''    array = (1 << MSB(@atomic atoms.highest)) * ATOM_STRUCT_SIZE'''),
    dict(id="CLAATOM-12 atom_space: the array's byte count is the sum, not the product",
         file=A, targets=T,
         old='''    array = (2 << MSB(@atomic atoms.highest)) * ATOM_STRUCT_SIZE''',
         new='''    array = (2 << MSB(@atomic atoms.highest)) + ATOM_STRUCT_SIZE'''),
    dict(id="CLAATOM-13 atom_space: the block of the array is that of highest - 1 (wrong at highest 2048)",
         file=A, targets=T,
         old='''    array = (2 << MSB(@atomic atoms.highest)) * ATOM_STRUCT_SIZE''',
         new='''    array = (2 << MSB((@atomic atoms.highest) - 1)) * ATOM_STRUCT_SIZE'''),
    dict(id="CLAATOM-14 atom_space: the hash table counts one byte per bucket",
         file=A, targets=T,
         old='''    table = (@atomic atoms.table).buckets * ATOM_POINTER_SIZE''',
         new='''    table = (@atomic atoms.table).buckets'''),
    dict(id="CLAATOM-15 atom_space: the texts start at one byte",
         file=A, targets=T,
         old='''    table = (@atomic atoms.table).buckets * ATOM_POINTER_SIZE
    data = 0''',
         new='''    table = (@atomic atoms.table).buckets * ATOM_POINTER_SIZE
    data = 1'''),
    dict(id="CLAATOM-16 atom_space: the walk ends after the first block (last starts true)",
         file=A, targets=T,
         old='''    i = 0
    last = false
    table = (@atomic atoms.table).buckets''',
         new='''    i = 0
    last = true
    table = (@atomic atoms.table).buckets'''),
    # candidate equivalent, declared: the atom at index 1 is the empty atom, length 0 (test_atom_table.jl "the empty atom,
    # index 1"; the built-ins start with `ATOM("")`), so skipping it adds 0 to `data`.
    dict(id="CLAATOM-17 atom_space: the walk starts at index 2, skipping the empty atom",
         file=A, targets=T,
         equivalent="the atom at index 1 is the empty atom (length 0: the built-ins start with ATOM(\"\"), src/pl-atom.jl registerBuiltinAtoms), so starting at index 2 adds the same 0 to `data`",
         old='''    index = 1
    i = 0
    last = false
    table = (@atomic atoms.table).buckets * ATOM_POINTER_SIZE
''',
         new='''    index = 2
    i = 0
    last = false
    table = (@atomic atoms.table).buckets * ATOM_POINTER_SIZE
'''),
    # candidate equivalent, declared: with `upto == high` the walk stops one pass later at the same total: the next pass clamps
    # its `upto` to `high`, which `index` already is, so its inner loop does not run (src/pl-atom.jl atom_space).
    dict(id="CLAATOM-18 atom_space: the last block is detected one pass late (upto > high)",
         file=A, targets=T,
         equivalent="when upto == high the next pass clamps its upto to high == index, so its inner `while index < upto` does not run: the total is the same (atom_space, the `if upto >= high` and the inner while)",
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto > high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-19 atom_space: the walk ends early at every block below high (upto < high)",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto < high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-20 atom_space: the last block stops one atom short",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high - 1
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-21 atom_space: the walk never ends (last stays false)",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = false
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-22 atom_space: the inner loop also reads index == upto",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index <= upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-23 atom_space: the atom is read one slot further in its block",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 2]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-24 atom_space: an atom that is no longer valid is counted",
         file=A, targets=T,
         old='''            if ATOM_IS_VALID(@atomic a.references)
                data += a.length''',
         new='''            if true
                data += a.length'''),
    dict(id="CLAATOM-25 atom_space: only an atom that is no longer valid is counted",
         file=A, targets=T,
         old='''            if ATOM_IS_VALID(@atomic a.references)
                data += a.length''',
         new='''            if !ATOM_IS_VALID(@atomic a.references)
                data += a.length'''),
    dict(id="CLAATOM-26 atom_space: a text counts one byte, not its length",
         file=A, targets=T,
         old='''                data += a.length ''',
         new='''                data += 1 '''),
    dict(id="CLAATOM-27 atom_space: the index steps by two",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 2
        end
        i += 1
    end
'''),
    dict(id="CLAATOM-28 atom_space: the block number steps by two",
         file=A, targets=T,
         old='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 1
    end
''',
         new='''    data = 0

    while !last
        upto = 2 << i
        high = @atomic atoms.highest
        b = @atomic atoms.array.blocks[i + 1]

        if upto >= high
            upto = high
            last = true
        end

        while index < upto
            a = (b::Vector{atom})[index - (1 << i) + 1]

            if ATOM_IS_VALID(@atomic a.references)
                data += a.length                        # TBD: malloc rounding?
            end
            index += 1
        end
        i += 2
    end
'''),
    dict(id="CLAATOM-29 atom_space: the texts are left out of the sum",
         file=A, targets=T,
         old='''    return array + table + data''',
         new='''    return array + table'''),
    dict(id="CLAATOM-30 atom_space: the hash table is left out of the sum",
         file=A, targets=T,
         old='''    return array + table + data''',
         new='''    return array + data'''),
    # ---- statistics(atom_space) (src/pl-prims.jl), aimed by the testset "swi_statistics(:atom_space)"
    dict(id="CLAATOM-31 statistics(atom_space) answers 0 again",
         file=P, targets=T,
         old='''        v.i = atom_space(ld.atoms)''',
         new='''        v.i = 0'''),
    dict(id="CLAATOM-32 statistics(atom_space) answers the atom count",
         file=P, targets=T,
         old='''        v.i = atom_space(ld.atoms)''',
         new='''        v.i = (@atomic ld.atoms.statistics_atoms)'''),
    # ---- pl_atom_hashstat (src/pl-fli.jl), aimed by the testset "$atom_hashstat/2"
    dict(id="CLAATOM-33 pl_atom_hashstat: a non-integer index is not refused",
         file=L, targets=T,
         old='''    if i === nothing || i < 0 || i >= t.buckets''',
         new='''    if i < 0 || i >= t.buckets'''),
    dict(id="CLAATOM-34 pl_atom_hashstat: -1 is accepted (i < -1)",
         file=L, targets=T,
         old='''    if i === nothing || i < 0 || i >= t.buckets''',
         new='''    if i === nothing || i < -1 || i >= t.buckets'''),
    dict(id="CLAATOM-35 pl_atom_hashstat: bucket 0 is refused (i <= 0)",
         file=L, targets=T,
         old='''    if i === nothing || i < 0 || i >= t.buckets''',
         new='''    if i === nothing || i <= 0 || i >= t.buckets'''),
    dict(id="CLAATOM-36 pl_atom_hashstat: the index `buckets` is accepted (i > t.buckets)",
         file=L, targets=T,
         old='''    if i === nothing || i < 0 || i >= t.buckets''',
         new='''    if i === nothing || i < 0 || i > t.buckets'''),
    dict(id="CLAATOM-37 pl_atom_hashstat: the last bucket is refused (i >= t.buckets - 1)",
         file=L, targets=T,
         old='''    if i === nothing || i < 0 || i >= t.buckets''',
         new='''    if i === nothing || i < 0 || i >= t.buckets - 1'''),
    dict(id="CLAATOM-38 pl_atom_hashstat: an index out of range succeeds",
         file=L, targets=T,
         old='''        return FFALSE                                       # fail''',
         new='''        return FTRUE                                        # fail'''),
    dict(id="CLAATOM-39 pl_atom_hashstat: the chain of the bucket before is walked",
         file=L, targets=T,
         old='''    a = @atomic :acquire t.table[i + 1]
    while a !== nothing''',
         new='''    a = @atomic :acquire t.table[i]
    while a !== nothing'''),
    dict(id="CLAATOM-40 pl_atom_hashstat: the count starts at 1",
         file=L, targets=T,
         old='''    m = 0
    a = @atomic :acquire t.table[i + 1]''',
         new='''    m = 1
    a = @atomic :acquire t.table[i + 1]'''),
    dict(id="CLAATOM-41 pl_atom_hashstat: the count steps by two",
         file=L, targets=T,
         old='''        m += 1
        a = @atomic :acquire a.next''',
         new='''        m += 2
        a = @atomic :acquire a.next'''),
    dict(id="CLAATOM-42 pl_atom_hashstat: only the first atom of a chain is counted",
         file=L, targets=T,
         old='''        a = @atomic :acquire a.next
    end
    release_atom_table(ld.atoms, ld)

    return PL_unify_integer(ld, n, m)''',
         new='''        a = nothing
    end
    release_atom_table(ld.atoms, ld)

    return PL_unify_integer(ld, n, m)'''),
    dict(id="CLAATOM-43 pl_atom_hashstat: answers the count plus one",
         file=L, targets=T,
         old='''PL_unify_integer(ld, n, m) ? FTRUE : FFALSE''',
         new='''PL_unify_integer(ld, n, m + 1) ? FTRUE : FFALSE'''),
    dict(id="CLAATOM-44 pl_atom_hashstat: unifies the index argument, not the count argument",
         file=L, targets=T,
         old='''PL_unify_integer(ld, n, m) ? FTRUE : FFALSE''',
         new='''PL_unify_integer(ld, idx, m) ? FTRUE : FFALSE'''),
    dict(id="CLAATOM-45 pl_atom_hashstat: the unification's answer is inverted",
         file=L, targets=T,
         old='''PL_unify_integer(ld, n, m) ? FTRUE : FFALSE''',
         new='''PL_unify_integer(ld, n, m) ? FFALSE : FTRUE'''),
    # ---- the `$atom_hashstat` row (src/pl-ext.jl), aimed by the testset "$atom_hashstat/2" (the system procedure) and the boot
    # image's missing-foreign pin (148)
    dict(id="CLAATOM-46 the `$atom_hashstat` row is not registered",
         file=X, targets=T,
         old='''    PL_extension("\\$atom_hashstat", 2, pl_atom_hashstat, 0x00),                # CLAATOM (pl-ext.c:167)
''',
         new=''''''),
    dict(id="CLAATOM-47 the `$atom_hashstat` row is registered with arity 3",
         file=X, targets=T,
         old='''PL_extension("\\$atom_hashstat", 2, pl_atom_hashstat, 0x00)''',
         new='''PL_extension("\\$atom_hashstat", 3, pl_atom_hashstat, 0x00)'''),
    # ---- pl_atom_references2_va (src/pl-fli.jl), aimed by the testset "$atom_references/2"
    dict(id="CLAATOM-48 pl_atom_references2_va: the two arguments are swapped",
         file=L, targets=T,
         old='''    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_get_atom_ex(ld, A1)''',
         new='''    A1, A2 = PL__t0 + 1, PL__t0
    a = PL_get_atom_ex(ld, A1)'''),
    dict(id="CLAATOM-49 pl_atom_references2_va: reads the second argument as the atom",
         file=L, targets=T,
         old='''    a = PL_get_atom_ex(ld, A1)
    if a !== nothing
        _, atom, _ = _deref_loc(ld, -(A1 + 1))''',
         new='''    a = PL_get_atom_ex(ld, A2)
    if a !== nothing
        _, atom, _ = _deref_loc(ld, -(A2 + 1))'''),
    dict(id="CLAATOM-50 pl_atom_references2_va: an atom is the failure branch (a === nothing)",
         file=L, targets=T,
         old='''    if a !== nothing
        _, atom, _ = _deref_loc(ld, -(A1 + 1))''',
         new='''    if a === nothing
        _, atom, _ = _deref_loc(ld, -(A1 + 1))'''),
    dict(id="CLAATOM-51 pl_atom_references2_va: answers the whole word, state bits and all",
         file=L, targets=T,
         old='''Int(ATOM_REF_COUNT(@atomic av.references))''',
         new='''Int(@atomic av.references)'''),
    dict(id="CLAATOM-52 pl_atom_references2_va: answers the text length, not the count",
         file=L, targets=T,
         old='''Int(ATOM_REF_COUNT(@atomic av.references))''',
         new='''Int(av.length)'''),
    dict(id="CLAATOM-53 pl_atom_references2_va: answers the count plus one",
         file=L, targets=T,
         old='''Int(ATOM_REF_COUNT(@atomic av.references))''',
         new='''Int(ATOM_REF_COUNT(@atomic av.references)) + 1'''),
    dict(id="CLAATOM-54 pl_atom_references2_va: unifies the atom argument with the count",
         file=L, targets=T,
         old='refs = Int(ATOM_REF_COUNT(@atomic av.references))\n        return PL_unify_integer(ld, A2, refs) ? FTRUE : FFALSE',
         new='refs = Int(ATOM_REF_COUNT(@atomic av.references))\n        return PL_unify_integer(ld, A1, refs) ? FTRUE : FFALSE'),
    dict(id="CLAATOM-55 pl_atom_references2_va: the unification's answer is inverted",
         file=L, targets=T,
         old='refs = Int(ATOM_REF_COUNT(@atomic av.references))\n        return PL_unify_integer(ld, A2, refs) ? FTRUE : FFALSE',
         new='refs = Int(ATOM_REF_COUNT(@atomic av.references))\n        return PL_unify_integer(ld, A2, refs) ? FFALSE : FTRUE'),
    dict(id="CLAATOM-56 pl_atom_references2_va: always reads the references of the nil atom",
         file=L, targets=T,
         old='''        av = atomValue(ld.atoms, atom)''',
         new='''        av = atomValue(ld.atoms, builtin_atom("nil"))'''),
    # ---- the `$atom_references` row (src/pl-fli.jl), aimed by the testset "$atom_references/2" (the system procedure) and the
    # boot image's pin
    dict(id="CLAATOM-57 the `$atom_references` row is not registered",
         file=L, targets=T,
         old='''    PL_extension("\\$atom_references", 2, pl_atom_references2_va, PL_FA_VARARGS),     # CLAATOM
''',
         new=''''''),
    dict(id="CLAATOM-58 the `$atom_references` row is registered with arity 3",
         file=L, targets=T,
         old='''PL_extension("\\$atom_references", 2, pl_atom_references2_va, PL_FA_VARARGS)''',
         new='''PL_extension("\\$atom_references", 3, pl_atom_references2_va, PL_FA_VARARGS)'''),
    # ---- is_identifier_text (src/os/pl-text.jl), aimed by the testset "is_identifier_text"
    dict(id="CLAATOM-59 is_identifier_text: the empty text is an identifier",
         file=S, targets=T,
         old='''    txt.length == 0 && return false

    if txt.encoding === ENC_ISO_LATIN_1''',
         new='''    txt.length == 0 && return true

    if txt.encoding === ENC_ISO_LATIN_1'''),
    dict(id="CLAATOM-60 is_identifier_text: a text of one unit is refused",
         file=S, targets=T,
         old='''    txt.length == 0 && return false

    if txt.encoding === ENC_ISO_LATIN_1''',
         new='''    txt.length <= 1 && return false

    if txt.encoding === ENC_ISO_LATIN_1'''),
    dict(id="CLAATOM-61 is_identifier_text: a Latin-1 text is read as ENC_WCHAR (the branch test changed)",
         file=S, targets=T,
         old='''    if txt.encoding === ENC_ISO_LATIN_1
        f_is_prolog_atom_start(Int(txt.text[1])) || return false''',
         new='''    if txt.encoding === ENC_WCHAR
        f_is_prolog_atom_start(Int(txt.text[1])) || return false'''),
    dict(id="CLAATOM-62 is_identifier_text: the Latin-1 first character is tested for identifier-continue, not atom-start",
         file=S, targets=T,
         old='''        f_is_prolog_atom_start(Int(txt.text[1])) || return false''',
         new='''        f_is_prolog_identifier_continue(Int(txt.text[1])) || return false'''),
    dict(id="CLAATOM-63 is_identifier_text: the Latin-1 first character is not tested",
         file=S, targets=T,
         old='''        f_is_prolog_atom_start(Int(txt.text[1])) || return false
        for i in 2:txt.length''',
         new='''        for i in 2:txt.length'''),
    dict(id="CLAATOM-64 is_identifier_text: the Latin-1 loop starts at the third character",
         file=S, targets=T,
         old='''        for i in 2:txt.length''',
         new='''        for i in 3:txt.length'''),
    dict(id="CLAATOM-65 is_identifier_text: the Latin-1 loop stops before the last character",
         file=S, targets=T,
         old='''        for i in 2:txt.length''',
         new='''        for i in 2:(txt.length - 1)'''),
    # candidate equivalent, declared: a character accepted by f_is_prolog_atom_start (PlIdStartW && !upper && != '_',
    # src/pl-read.jl:127) is accepted by f_is_prolog_identifier_continue (PlIdContW || '_', :131): ID_Start is a subset of
    # ID_Continue, so testing the first character again as a continue character cannot refuse what start accepted.
    dict(id="CLAATOM-66 is_identifier_text: the Latin-1 loop also tests the first character as a continue character",
         file=S, targets=T,
         equivalent="a character accepted by f_is_prolog_atom_start (PlIdStartW && !upper && != '_', src/pl-read.jl:127) is accepted by f_is_prolog_identifier_continue (PlIdContW || '_', src/pl-read.jl:131): ID_Start is a subset of ID_Continue",
         old='''        for i in 2:txt.length''',
         new='''        for i in 1:txt.length'''),
    dict(id="CLAATOM-67 is_identifier_text: the Latin-1 loop tests atom-start, not identifier-continue",
         file=S, targets=T,
         old='''            f_is_prolog_identifier_continue(Int(txt.text[i])) || return false''',
         new='''            f_is_prolog_atom_start(Int(txt.text[i])) || return false'''),
    dict(id="CLAATOM-68 is_identifier_text: the Latin-1 loop does not refuse a bad character",
         file=S, targets=T,
         old='''            f_is_prolog_identifier_continue(Int(txt.text[i])) || return false''',
         new='''            f_is_prolog_identifier_continue(Int(txt.text[i])) || continue'''),
    dict(id="CLAATOM-69 is_identifier_text: a good Latin-1 identifier is refused",
         file=S, targets=T,
         old='''            f_is_prolog_identifier_continue(Int(txt.text[i])) || return false
        end
        return true''',
         new='''            f_is_prolog_identifier_continue(Int(txt.text[i])) || return false
        end
        return false'''),
    dict(id="CLAATOM-70 is_identifier_text: the wide text's first character is read at unit 1, not 0",
         file=S, targets=T,
         old='''        f_is_prolog_atom_start(_wchar_at(txt, 0)) || return false''',
         new='''        f_is_prolog_atom_start(_wchar_at(txt, 1)) || return false'''),
    dict(id="CLAATOM-71 is_identifier_text: the wide text's first character is tested for identifier-continue",
         file=S, targets=T,
         old='''        f_is_prolog_atom_start(_wchar_at(txt, 0)) || return false''',
         new='''        f_is_prolog_identifier_continue(_wchar_at(txt, 0)) || return false'''),
    dict(id="CLAATOM-72 is_identifier_text: the wide text's first character is not tested",
         file=S, targets=T,
         old='''        f_is_prolog_atom_start(_wchar_at(txt, 0)) || return false
''',
         new=''''''),
    dict(id="CLAATOM-73 is_identifier_text: the wide loop starts at the third character",
         file=S, targets=T,
         old='''        for i in 1:(txt.length - 1)
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false''',
         new='''        for i in 2:(txt.length - 1)
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false'''),
    dict(id="CLAATOM-74 is_identifier_text: the wide loop stops before the last character",
         file=S, targets=T,
         old='''        for i in 1:(txt.length - 1)
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false''',
         new='''        for i in 1:(txt.length - 2)
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false'''),
    dict(id="CLAATOM-75 is_identifier_text: the wide loop reads one character past the text",
         file=S, targets=T,
         old='''        for i in 1:(txt.length - 1)
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false''',
         new='''        for i in 1:txt.length
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false'''),
    dict(id="CLAATOM-76 is_identifier_text: the wide loop tests atom-start, not identifier-continue",
         file=S, targets=T,
         old='''            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false''',
         new='''            f_is_prolog_atom_start(_wchar_at(txt, i)) || return false'''),
    dict(id="CLAATOM-77 is_identifier_text: the wide loop does not refuse a bad character",
         file=S, targets=T,
         old='''            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false''',
         new='''            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || continue'''),
    dict(id="CLAATOM-78 is_identifier_text: a good wide identifier is refused",
         file=S, targets=T,
         old='''            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false
        end
        return true''',
         new='''            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false
        end
        return false'''),
    dict(id="CLAATOM-79 is_identifier_text: any other encoding is read as wide text (the ENC_WCHAR test is always true)",
         file=S, targets=T,
         old='''    elseif txt.encoding === ENC_WCHAR
        f_is_prolog_atom_start(_wchar_at(txt, 0))''',
         new='''    elseif true
        f_is_prolog_atom_start(_wchar_at(txt, 0))'''),
    dict(id="CLAATOM-80 is_identifier_text: the guard on any other encoding is dropped",
         file=S, targets=T,
         old='''        @assert false "is_identifier_text:''',
         new='''        @assert true "is_identifier_text:'''),
]
