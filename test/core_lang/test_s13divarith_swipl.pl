% ORIGINAL: rows of test_s13divarith_swipl.jl: an arithmetic "x" is one code point; a surrogate
% (U+D800..U+DFFF) is none (pl-arith.c arithChar, VALID_CODE_POINT).
t0(R) :- C = 0xD800, catch((X is [C], R = X), error(F, _), R = err(F)).
t1(R) :- C = 0xDFFF, catch((X is [C], R = X), error(F, _), R = err(F)).
t2(R) :- C = 0xD7FF, catch((X is [C], R = X), error(F, _), R = err(F)).
t3(R) :- C = 0xE000, catch((X is [C], R = X), error(F, _), R = err(F)).
t4(R) :- set_prolog_flag(optimise, true),
    catch((assertz((s13p(Y) :- Y is [0xD800])), R = asserted), error(F, _), R = err(F)),
    set_prolog_flag(optimise, false).
t5(R) :- set_prolog_flag(optimise, true), assertz((s13q(Y) :- Y is [0xE000])),
    set_prolog_flag(optimise, false), s13q(R).
