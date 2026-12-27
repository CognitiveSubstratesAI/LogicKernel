% ORIGINAL: no swipl-devel counterpart. A run of no script does not count: each script of packages/chr/Tests defines the
% predicate of its own name in user.
pk_chr_scripts_ran :-
    forall(member(P, [dense_int, fibonacci, leq, passive_check, passive_check2, primes,
                      trigger_no_active_occurrence, zebra]),
           current_predicate(user:P/0)).
