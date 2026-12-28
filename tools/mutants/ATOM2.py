# ORIGINAL: ATOM2's mutant list (the atom GC's sweep on the table alone, src/pl-atom.jl: markAtom, unmarkAtoms, invalidateAtom, destroyAtom, collectAtoms, PL_agc_hook, findAtomSelf, checkAtoms_src, resetListAtoms and their helpers).
# tools/mutants/ATOM2.py - the mutation battery of ATOM2 (swipl-devel 18168e62), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). The format is tools/mutate_drive.py's: `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `targets`, optional `equivalent`.
# The mutated code is the NEW code of `git diff 803b4dba6..HEAD -- src/` (the end of src/pl-atom.jl, "ATOM2"); nothing else
# runs it (no caller yet), so the TARGETS are the step's own file, test/core_lang/test_atom2_swipl.jl, and for rows 24-29 the files
# that reach the per-type counters (D-0238: the list is every file that exercises the mutated code).
# `equivalent` mutants are declared with the code reason; each must SURVIVE (a catch refutes the claim).
# The `old` strings were written BEFORE `tools/warm.sh fmt` (no Julia run in the code-ahead step): re-check them after it
# (`python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/ATOM2.py`; mutate_drive.py refuses a string not found exactly once).
T = ["test/core_lang/test_atom2_swipl.jl"]
# Rows 24-29 mutate the per-type counters, which more than the step's file runs (D-0238; found by the callers in src/pl-atom.jl):
#   sub_size            <- del_type_live (invalidateAtom), del_type_units (register_atom, bump_atom_references, PL_blob_gc_released)
#   del_type_live       <- invalidateAtom (test_atom2_swipl.jl; test_atom_api_swipl.jl calls it directly)
#   add_type_units      <- unregister_atom (test_atomgap1_swipl.jl), collectAtoms (test_atom2_swipl.jl), direct in test_atom_api_swipl.jl
T_SUB = T + ["test/core_lang/test_atom_api_swipl.jl", "test/core_lang/test_atomgap1_swipl.jl"]
T_LIVE = T + ["test/core_lang/test_atom_api_swipl.jl"]
T_UNITS = T_SUB
# the baseline runs the union (mutate_ci refuses a row target outside TARGETS)
TARGETS = T_SUB
A = "src/pl-atom.jl"

# the unlink of an atom from its chain occurs twice (invalidateAtom, resetListAtoms): each `old` carries its own first lines
INV_HEAD = '''    if a.type.flags & PL_BLOB_UNIQUE != 0
        @label redo
        table = @atomic atoms.table
        v = (a.hash_value & UInt32(table.buckets - 1)) + 1
        ap = @atomic table.table[v]

        if ap === a                                     # COMPARE_AND_SWAP_PTR(head, a, a->next): an insert came first, redo
            (@atomicreplace table.table[v] a => (@atomic a.next)).success || @goto redo
'''
RST_HEAD = '''    if String(a.name[1:(a.length)]) != "."
        table = @atomic atoms.table
        v = (a.hash_value & UInt32(table.buckets - 1)) + 1
        ap = @atomic table.table[v]

        if ap === a
            @atomic table.table[v] = @atomic a.next
'''
MID = '''            while true
                @assert ap !== nothing                  # MT: TBD: failed a few times!?
                n = @atomic ap.next
                if n === a
                    @atomic ap.next = @atomic a.next
'''
INV_ELSE = '        else                                            # inserts are made at the head only: no compare-and-swap here\n'
RST_ELSE = "            @atomic table.table[v] = @atomic a.next\n        else\n"


def M(n, what, old, new, equivalent=None, targets=None):
    d = dict(id="ATOM2-%d %s" % (n, what), file=A, targets=targets or T, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # ---- markAtom
    M(1, "markAtom: the first atom past the built-ins is not markable (i <= builtin)",
      "    i < atoms.builtin && return nothing                 # locked range",
      "    i <= atoms.builtin && return nothing                # locked range"),
    M(2, "markAtom: the last built-in is markable (builtin - 1)",
      "    i < atoms.builtin && return nothing                 # locked range",
      "    i < atoms.builtin - 1 && return nothing             # locked range"),
    M(3, "markAtom: the built-in range test is dropped",
      "    i < atoms.builtin && return nothing                 # locked range\n",
      ""),
    M(4, "markAtom: an index equal to highest is read as an atom (i > highest)",
      "    i >= (@atomic atoms.highest) && return nothing                # not an atom",
      "    i > (@atomic atoms.highest) && return nothing                 # not an atom",
      equivalent="the slot at index `highest` is a never-used one of an allocated block (references 0, `virgin`: allocateAtomBlock), so ATOM_IS_VALID is false and nothing is marked; a block boundary at highest is not reached by any case"),
    M(5, "markAtom: the range test above is dropped (a word past highest reads a missing block)",
      "    i >= (@atomic atoms.highest) && return nothing                # not an atom\n",
      ""),
    M(6, "markAtom: an atom that is not valid is marked too",
      "    if ATOM_IS_VALID(ref) && !ATOM_IS_MARKED(ref)",
      "    if !ATOM_IS_MARKED(ref)"),
    M(7, "markAtom: the mark is not set",
      '        @atomic ap.references |= ATOM_MARKED_REFERENCE  # ATOMIC_OR\n    end\n    return nothing',
      '        @atomic ap.references |= UInt32(0)\n    end\n    return nothing'),
    M(8, "markAtom: marked already is not asked (|= is idempotent)",
      "    if ATOM_IS_VALID(ref) && !ATOM_IS_MARKED(ref)",
      "    if ATOM_IS_VALID(ref)",
      equivalent="`ap.references |= ATOM_MARKED_REFERENCE` on a marked atom changes nothing (the `ATOMIC_OR` is idempotent; the test exists upstream only to skip the debug log line)"),
    # ---- unmarkAtoms
    M(9, "unmarkAtoms: starts at index 1, clearing the built-ins' marks",
      "function unmarkAtoms(atoms::atoms_t)::Nothing\n    index = atoms.builtin",
      "function unmarkAtoms(atoms::atoms_t)::Nothing\n    index = 1"),
    M(10, "unmarkAtoms: the mark is cleared by zeroing the word",
      "            if ATOM_IS_MARKED(@atomic a.references)\n                @atomic a.references &= ~ATOM_MARKED_REFERENCE",
      "            if ATOM_IS_MARKED(@atomic a.references)\n                @atomic a.references = UInt32(0)"),
    M(11, "unmarkAtoms: only the first block is swept",
      "function unmarkAtoms(atoms::atoms_t)::Nothing\n    index = atoms.builtin\n    i = MSB(index)\n    last = false\n",
      "function unmarkAtoms(atoms::atoms_t)::Nothing\n    index = atoms.builtin\n    i = MSB(index)\n    last = true\n"),
    # ---- invalidateAtom
    M(12, "invalidateAtom: a changed references word is not refused",
      '    (@atomicreplace a.references ref => ATOM_PRE_DESTROY_REFERENCE).success || return false\n',
      '    (@atomicreplace a.references ref => ATOM_PRE_DESTROY_REFERENCE).success && return false\n'),
    M(13, "invalidateAtom: the release hook's answer is read the wrong way",
      "        if !_ask_agc_hook(a, release)",
      "        if _ask_agc_hook(a, release)"),
    M(14, "invalidateAtom: a refusing release hook leaves the references word changed",
      '        if !_ask_agc_hook(a, release)\n            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ref\n',
      '        if !_ask_agc_hook(a, release)\n            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ATOM_PRE_DESTROY_REFERENCE\n'),
    M(15, "invalidateAtom: the GC hook is asked even when a release hook answered",
      "        end\n    elseif gc_hook !== nothing",
      "        end\n    end\n    if gc_hook !== nothing"),
    M(16, "invalidateAtom: a refusing GC hook leaves the references word changed",
      "            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ref\n            return false                                # foreign hooks says `no'",
      "            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ATOM_PRE_DESTROY_REFERENCE\n            return false                                # foreign hooks says `no'"),
    M(17, "invalidateAtom: the invalidated atom keeps the pre-destroy word",
      '    @atomic :release a.references = ATOM_DESTROY_REFERENCE\n\n    a.type.flags & PL_BLOB_UNIQUE != 0',
      '    @atomic :release a.references = ATOM_PRE_DESTROY_REFERENCE\n\n    if a.type.flags & PL_BLOB_UNIQUE != 0'),
    M(18, "invalidateAtom: every atom is unlinked, not only the unique ones",
      INV_HEAD.split("\n", 1)[0] + "\n        @label redo\n        table = @atomic atoms.table",
      "    if true\n        @label redo\n        table = @atomic atoms.table"),
    M(19, "invalidateAtom: the head of the chain is replaced by nothing",
      INV_HEAD, INV_HEAD.replace("=> (@atomic a.next)", "=> nothing")),
    M(20, "invalidateAtom: a middle atom's predecessor is cut off the rest of the chain",
      INV_ELSE + MID, INV_ELSE + MID.replace("= @atomic a.next", "= nothing")),
    M(21, "invalidateAtom: the type's live statistics are not decremented",
      "    reg === nothing || del_type_live(reg, a)\n",
      "    reg === nothing || nothing\n"),
    M(22, "invalidateAtom: the atom is not put on the list",
      "    push!(chain, a)\n    atoms.check_freed || (a.length = 0)",
      "    atoms.check_freed || (a.length = 0)"),
    M(23, "invalidateAtom: the length stays",
      "    push!(chain, a)\n    atoms.check_freed || (a.length = 0)",
      "    push!(invalid, a)\n    a.length = a.length"),
    # ---- helpers
    M(24, "sub_size: wraps",
      "        new = old > units ? old - units : 0",
      "        new = old - units", targets=T_SUB),
    M(25, "sub_size: an equal count is not zero",
      "        new = old > units ? old - units : 0",
      "        new = old >= units ? old - units : 0",
      equivalent="for cnt == units both branches give 0 (`cnt - units` is 0)", targets=T_SUB),
    M(26, "del_type_live: the live count is not decremented",
      "    @atomic reg.live -= 1                               # ATOMIC_DEC(&a->type->live)",
      "    @atomic reg.live -= 0                                       # ATOMIC_DEC(&a->type->live)", targets=T_LIVE),
    M(27, "del_type_live: the space is not decremented",
      "    sub_size(reg, Val(:space), a.length)  ",
      "    @atomic reg.space = (@atomic reg.space)  ", targets=T_LIVE),
    M(28, "add_type_units: counted for a type without a margin",
      "    reg.gc_margin != 0 && (@atomic reg.unregistered += a.length)",
      "    @atomic reg.unregistered += a.length", targets=T_UNITS),
    M(29, "add_type_units: the units are not the length",
      "    reg.gc_margin != 0 && (@atomic reg.unregistered += a.length)",
      "    reg.gc_margin != 0 && (@atomic reg.unregistered += 1)", targets=T_UNITS),
    # ---- destroyAtom
    M(30, "destroyAtom: the type stays",
      '    a.type = ATOM_TYPE_INVALID\n    @atomic :release a.references = UInt32(0)\n',
      '    @atomic :release a.references = UInt32(0)\n'),
    M(31, "destroyAtom: the slot is not free",
      '    @atomic :release a.references = UInt32(0)\n\n    index = indexAtom(a.atom)',
      '    @atomic :release a.references = UInt32(1)\n\n    index = indexAtom(a.atom)'),
    M(32, "destroyAtom: no_hole_before is raised, not lowered",
      "    index = indexAtom(a.atom)\n    atoms.no_hole_before > index && (atoms.no_hole_before = index)",
      "    index = indexAtom(a.atom)\n    atoms.no_hole_before < index && (atoms.no_hole_before = index)"),
    M(33, "destroyAtom: no_hole_before is not lowered",
      "    index = indexAtom(a.atom)\n    atoms.no_hole_before > index && (atoms.no_hole_before = index)",
      "    index = indexAtom(a.atom)\n    atoms.no_hole_before > index && (atoms.no_hole_before = atoms.no_hole_before)"),
    M(34, "destroyAtom: the name is not replaced",
      '    a.name = Vector{UInt8}(codeunits("<reclaimed>"))\n',
      ""),
    # ---- collectAtoms
    M(35, "collectAtoms: the sweep starts at index 1 (built-ins collected)",
      "    reclaimed = 0\n    unregistered = 0\n    index = atoms.builtin",
      "    reclaimed = 0\n    unregistered = 0\n    index = 1"),
    M(36, "collectAtoms: the types' unregistered counters are not reset",
      "        @atomic r.unregistered = 0                              # recomputed by the scan below\n",
      "        @atomic r.unregistered += 0                             # recomputed by the scan below\n"),
    M(37, "collectAtoms: invalid slots are swept too",
      "            if ATOM_IS_VALID(ref) && !ATOM_IS_LOCAL(ref)        # SYNC: 10.1.21. a local atom is owned by a thread\n                if !ATOM_IS_MARKED(ref) && ATOM_REF_COUNT(ref) == 0",
      "            if true\n                if !ATOM_IS_MARKED(ref) && ATOM_REF_COUNT(ref) == 0"),
    M(38, "collectAtoms: a marked atom is collected",
      "                if !ATOM_IS_MARKED(ref) && ATOM_REF_COUNT(ref) == 0",
      "                if ATOM_REF_COUNT(ref) == 0"),
    M(39, "collectAtoms: an atom with references is collected",
      "                if !ATOM_IS_MARKED(ref) && ATOM_REF_COUNT(ref) == 0",
      "                if !ATOM_IS_MARKED(ref)"),
    M(40, "collectAtoms: a survivor keeps its mark",
      "                    if ATOM_IS_MARKED(ref)              # do not dirty the others",
      "                    if false                            # do not dirty the others"),
    M(41, "collectAtoms: every survivor is counted unregistered",
      "                    if ATOM_REF_COUNT(ref) == 0\n                        unregistered += 1",
      "                    if true\n                        unregistered += 1"),
    M(42, "collectAtoms: the units of a survivor are not added to its type",
      "                        reg === nothing || add_type_units(reg, a)\n",
      "                        reg === nothing || nothing\n"),
    M(43, "collectAtoms: the destroyed atoms stay on the list",
      "            deleteat!(invalid, j)\n",
      "            nothing\n"),
    M(44, "collectAtoms: the reclaimed ones are not counted",
      "            reclaimed += 1\n            deleteat!(invalid, j)",
      "            reclaimed += 0\n            deleteat!(invalid, j)"),
    M(45, "collectAtoms: the survivors count accumulates over sweeps",
      "    atoms.non_garbage = unregistered\n    @atomic atoms.unregistered = unregistered",
      "    @atomic atoms.unregistered += unregistered\n    atoms.non_garbage = unregistered"),
    M(46, "collectAtoms: the types' non_garbage is not set",
      "        r.non_garbage = @atomic r.unregistered\n",
      "        r.non_garbage = 0\n"),
    M(47, "collectAtoms: only the first block is swept",
      "    index = atoms.builtin\n    i = MSB(index)\n    last = false\n\n    for r in atoms.types",
      "    index = atoms.builtin\n    i = MSB(index)\n    last = true\n\n    for r in atoms.types"),
    # ---- PL_agc_hook
    M(48, "PL_agc_hook: the new hook is not installed",
      "    atoms.gc_hook = new                                 # GD->atoms.gc_hook = new\n",
      "    atoms.gc_hook = old\n"),
    M(49, "PL_agc_hook: the new hook is returned",
      "    atoms.gc_hook = new                                 # GD->atoms.gc_hook = new\n\n    return old",
      "    atoms.gc_hook = new\n\n    return new"),
    # ---- findAtomSelf, checkAtoms_src
    M(50, "findAtomSelf: a chain is searched from its second atom",
      "    ap = head\n\n    while ap !== nothing\n        if ap === a\n            release_atom_table(atoms, ld)",
      "    ap = head === nothing ? head : (@atomic head.next)\n\n    while ap !== nothing\n        if ap === a\n            release_atom_table(atoms, ld)"),
    M(51, "checkAtoms_src: a missing name is not an error",
      "                if length(a.name) < a.length ||",
      "                if length(a.name) > a.length ||"),
    M(52, "checkAtoms_src: the error is not counted",
      "                    errors += 1\n",
      "                    errors += 0\n"),
    M(53, "checkAtoms_src: every atom is looked for on its chain",
      "                if a.type.flags & PL_BLOB_UNIQUE != 0\n                    if !findAtomSelf(atoms, a, ld)",
      "                if a.type.flags & PL_BLOB_UNIQUE == 0\n                    if !findAtomSelf(atoms, a, ld)"),
    M(54, "checkAtoms_src: an atom that is found is reported",
      "                    if !findAtomSelf(atoms, a, ld)",
      "                    if findAtomSelf(atoms, a, ld)"),
    M(55, "checkAtoms_src: invalid atoms are checked too",
      "            if ATOM_IS_VALID(@atomic a.references)\n                if length(a.name) < a.length ||",
      "            if true\n                if length(a.name) < a.length ||"),
    # ---- resetListAtoms
    M(56, "resetListAtoms: a table already in traditional shape is reset again",
      '    if String(a.name[1:(a.length)]) != "."',
      '    if String(a.name[1:(a.length)]) == "."'),
    M(57, "resetListAtoms: the new text keeps the old length",
      "        a.length = 1\n",
      "        a.length = 3\n"),
    M(58, "resetListAtoms: the hash value is not recomputed",
      "        a.hash_value = MurmurHashAligned2(s, a.length, MURMUR_SEED)\n",
      "        a.hash_value = a.hash_value\n"),
    M(59, "resetListAtoms: `.` is not put into its chain over the atoms already there",
      "        @atomic a.next = @atomic table.table[v]\n        @atomic table.table[v] = a\n    end\n\n    nil = ",
      "        @atomic a.next = nothing\n        @atomic table.table[v] = a\n    end\n\n    nil = "),
    M(60, "resetListAtoms: `.` is not put into its chain",
      "        @atomic a.next = @atomic table.table[v]\n        @atomic table.table[v] = a\n    end\n\n    nil = ",
      "        @atomic a.next = @atomic table.table[v]\n    end\n\n    nil = "),
    M(61, "resetListAtoms: `[]` stays a reserved symbol",
      "    nil.type = text_atom\n",
      "    nil.type = nil.type\n"),
    M(62, "resetListAtoms: `[|]` stays on its old chain",
      RST_HEAD, RST_HEAD.replace("            @atomic table.table[v] = @atomic a.next\n", "            @atomic table.table[v] = a\n")),
    M(63, "resetListAtoms: a middle atom's predecessor is cut off the rest of the old chain",
      RST_ELSE + MID, RST_ELSE + MID.replace("= @atomic a.next", "= nothing")),
    # ---- compare_unavailable, ATOM_IS_MARKED
    M(64, "compare_unavailable: bytes compare as signed",
      "        va != vb && return va < vb ? CMP_LESS : CMP_GREATER",
      "        va != vb && return Int8(va) < Int8(vb) ? CMP_LESS : CMP_GREATER"),
    M(65, "compare_unavailable: the length is compared before the text",
      "    for i in 1:l                                        # memcmp(): unsigned bytes",
      "    la != lb && return la < lb ? CMP_LESS : CMP_GREATER\n    for i in 1:l                                        # memcmp(): unsigned bytes"),
    M(66, "compare_unavailable: the shorter text does not come first",
      "    la != lb && return la < lb ? CMP_LESS : CMP_GREATER\n\n    # distinct",
      "    la != lb && return la > lb ? CMP_LESS : CMP_GREATER\n\n    # distinct"),
    M(67, "compare_unavailable: equal text of distinct blobs is equal",
      "    return a < b ? CMP_LESS : (a > b ? CMP_GREATER : CMP_EQUAL)",
      "    return CMP_EQUAL"),
    M(68, "ATOM_IS_MARKED: reads the valid bit",
      "ATOM_IS_MARKED(ref::UInt32)::Bool = (ref & ATOM_MARKED_REFERENCE) != 0",
      "ATOM_IS_MARKED(ref::UInt32)::Bool = (ref & ATOM_VALID_REFERENCE) != 0"),
    M(69, "collectAtoms: the table's non_garbage is not set",
      "    atoms.non_garbage = unregistered\n    @atomic atoms.unregistered = unregistered",
      "    @atomic atoms.unregistered = unregistered"),
    M(70, "collectAtoms: the table's non_garbage is the reclaimed count",
      "    atoms.non_garbage = unregistered\n    @atomic atoms.unregistered = unregistered",
      "    @atomic atoms.unregistered = unregistered\n    atoms.non_garbage = reclaimed"),
]

# SYNC 10.1.21: the unlinking is a function of its own (`unlinkAtom`); rows 18 to 20 are SYF-U1 to SYF-U3 of SYNC10121F.py.
MUTANTS = [x for x in MUTANTS if x["id"].split(" ")[0] not in ("ATOM2-18", "ATOM2-19", "ATOM2-20")]
