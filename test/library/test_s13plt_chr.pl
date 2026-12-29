% ORIGINAL: no swipl-devel counterpart. A run of no script does not count: each script of packages/chr/Tests is a module that
% exports the predicate of its own name, imported by the module that loads it, test_chr (asked of swipl 10.1.12).
pk_chr_scripts_ran :-
    forall(member(P, [dense_int, fibonacci, leq, passive_check, passive_check2, primes,
                      sandbox_debug, trigger_no_active_occurrence, zebra]),
           current_predicate(test_chr:P/0)).
