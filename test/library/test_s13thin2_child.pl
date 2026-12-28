% ORIGINAL (S13THIN2): the rows of test_s13thin2_swipl.jl that send REAL signals: the kernel runs them in a child process, through `main`.
% test_s13thin2_child.out: ~/.local/swipl-pin2-af9e2e7e/bin/swipl -q -f none -F none -g go,halt test_s13thin2_child.pl
h(_) :- writeln(handled).

go :-
    shell('kill -INT $PPID', S1), writeln(S1), sleep(0.3), writeln(after_default),
    on_signal(int, _, h),
    shell('kill -INT $PPID', S2), writeln(S2), sleep(0.3), writeln(after_handler),
    current_prolog_flag(pid, P), format(atom(C), '(sleep 0.3; kill -INT ~w) &', [P]),
    shell(C), sleep(2), writeln(end).
