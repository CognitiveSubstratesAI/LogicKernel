% ORIGINAL (S13THIN2): the rows of test_s13thin2_swipl.jl that send REAL signals: the kernel runs them in a child process, through `main`.
% test_s13thin2_child.out: ~/.local/swipl-pin2-af9e2e7e/bin/swipl -q -f none -F none -g go,halt test_s13thin2_child.pl
h(_) :- writeln(handled).

go :-
    shell('kill -INT $PPID', S1), writeln(S1), sleep(0.3), writeln(after_default),
    % the shell sends the signal as soon as it runs: 200 times, for the start of a shell is a short time to hit
    ( between(1, 200, _), shell('kill -INT $PPID', S0), S0 \== 0 -> writeln(S0) ; writeln(quick) ),
    % the shell itself keeps the default action
    catch(shell('kill -INT $$; echo no'), error(E, _), true), print(E), nl,
    on_signal(int, _, h),
    shell('kill -INT $PPID', S2), writeln(S2), sleep(0.3), writeln(after_handler),
    current_prolog_flag(pid, P), format(atom(C), '(sleep 0.3; kill -INT ~w) &', [P]),
    shell(C), sleep(2), writeln(end).
