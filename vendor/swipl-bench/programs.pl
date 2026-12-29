% ORIGINAL: the programs vendor/swipl-bench holds and how often run.pl runs each, for upstream's run.pl, which loads this file (S13FOLD2).
% The counts are what `swipl run.pl --calibrate` of swipl 11.1.0 printed for about one second a program (27 Dec 2026, a loaded machine).
% Every program here runs on this kernel, so run.pl's two tests for other systems have nothing to refuse.

program(derive, 99438).
program(det, 61).
program(divide10, 200391).
program(eval, 2430).
program(fib, 42).
program(log10, 509373).
program(moded_path, 8775).
program(nreverse, 22732).
program(ops8, 252027).
program(qsort, 7210).
program(queens_clpfd, 58).
program(query, 1405).
program(serialise, 17560).
program(sieve, 10).
program(times10, 230555).

program_condition(none, true).

system_satisfies(true).
