# ORIGINAL: S13DIVATOM1's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVATOM1.py: pl-atom.c from line 909 on against the C, function by function: the repairs it made. Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN (edit-only).
DA = "test/core_lang/test_s13divatom1_swipl.jl"
API = "test/core_lang/test_atom_api_swipl.jl"
Q10 = "test/core_lang/test_q10_swipl.jl"
ATOM3 = "test/core_lang/test_atom3_swipl.jl"
TARGETS = [DA, API, Q10, ATOM3]
A = "src/pl-atom.jl"
F = "src/pl-fli.jl"

MUTANTS = [
    dict(id="S13DIVATOM1-1 current_blob answers <garbage_collected> (KILL DA)", file=F, targets=[DA, API, Q10],
         old="                    at.atom != ATOM_garbage_collected &&\n", new=""),
    dict(id="S13DIVATOM1-2 current_blob takes no reference (KILL DA)", file=F, targets=[DA, API, Q10],
         old="                    bump_scanned_references(atoms, at, refs, btype, ld) ", new="                    true "),
    dict(id="S13DIVATOM1-3 the answer keeps its reference (KILL DA)", file=F, targets=[DA, API, Q10],
         old="                    PL_unregister_atom(atoms, at.atom, ld)\n                    return rc", new="                    return rc"),
    dict(id="S13DIVATOM1-4 a blob passed over keeps its reference (KILL DA)", file=F, targets=[DA, API, Q10],
         old="                        PL_unregister_atom(atoms, at.atom, ld)\n                        index += 1\n", new="                        index += 1\n"),
    dict(id="S13DIVATOM1-5 the bytes of a new atom are not counted (KILL DA)", file=A, targets=[DA],
         old="        @atomic atoms.atom_string_space += length + pad ", new="        # "),
    dict(id="S13DIVATOM1-6 the padding is not counted (KILL DA)", file=A, targets=[DA],
         old="        @atomic atoms.atom_string_space += length + pad ", new="        @atomic atoms.atom_string_space += length "),
    dict(id="S13DIVATOM1-7 the bytes of a collected atom stay counted (KILL DA)", file=A, targets=[DA],
         old="        @atomic atoms.atom_string_space -= slen ", new="        # "),
    dict(id="S13DIVATOM1-8 the freed bytes are not counted (KILL DA)", file=A, targets=[DA],
         old="        @atomic atoms.atom_string_space_freed += slen ", new="        # "),
    dict(id="S13DIVATOM1-9 a table is made while the database is cleaned up (KILL DA)", file=A, targets=[DA],
         old="gd.halt_cleaning != CLN_NORMAL && return true\n", new="false && return true\n"),
    dict(id="S13DIVATOM1-10 AGC_wanted compares signed numbers (KILL DA)", file=A, targets=[DA, ATOM3],
         old='    (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt &&\n        return true',
         new="    (@atomic atoms.unregistered) >= atoms.non_garbage + atoms.margin && return true"),
    dict(id="S13DIVATOM1-11 considerAGC compares signed numbers (KILL DA)", file=A, targets=[DA, ATOM3],
         old="    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n",
         new="    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) >= atoms.non_garbage + atoms.margin\n"),
    dict(id="S13DIVATOM1-12 a wide name is written as bytes (KILL DA)", file=A, targets=[DA],
         old="        if enc === 'W'  ", new="        if false  "),
    dict(id="S13DIVATOM1-13 a released blob goes to its type's hook (KILL DA)", file=A, targets=[DA, ATOM3],
         old="if release !== nothing && !blob_name_is_null(a.type, a.length, a.name)", new="if release !== nothing"),
]
