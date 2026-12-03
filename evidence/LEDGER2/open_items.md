# LEDGER-2: open items (not equivalents)

## D1-37 (list D1f): OPEN ITEM for the audit, D-1179 (2), D-1184 (3)
Mutant: `'$record_clause'/4` does not check that the clause is live (tools/mutants/D1f.py, the `@assert (clause.flags & CL_ERASED) == 0`
line replaced by `nothing`). The declared equivalent in the list ("the clause was added by assert_term! in the line before") is not accepted:
D-1179 (2) ruled it observable, and D-1184 (3) records that no deterministic kernel-only row exists. It stays out of
evidence/equivalents.tsv (a row there reads as an accepted equivalent in tools/verdict_read.py); the open state is the row in
evidence/survivors.tsv (status `open`, owner AUDIT, d_entry D-1184). The verdict stays BLOCKED for D1-37 until the audit rules.
