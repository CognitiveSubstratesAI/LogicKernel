% GMP1: the program of test/core_lang/test_gmp_hooks.jl. Each t_*(R) is asked for every answer (at most 50).
% pl-gmp.c mp_alloc/mp_realloc: a result the allocator may not give (gmp_check_size, pl-gmp.c:130-146) is a resource error, the same for a shift and a power.
t_bigshift(R) :- catch(( _ is 1<<(1<<40) ), error(resource_error(S), _), true), R = S.
t_bigpowtoo(R) :- catch(( _ is 7**(1<<40) ), error(resource_error(S), _), true), R = S.
% pl-gmp.c mp_alloc: a result of 7925 bits (991 bytes, under the 1000-byte bound of gmp_check_size) and one of 31700 bits (3963 bytes, over it, under the stack limit) are made and are exact.
t_bigpow(R) :- X is 3**5000, R is X mod 1000000007.
t_bigbig(R) :- X is 3**20000, R is X mod 1000000007.
% pl-gmp.c mp_realloc: a number grown six times (the limbs of the result grow, 2**1000 ... 2**6000).
t_biggrow(R) :- findall(N, (between(1, 6, I), E is I*1000, N is (2**E) mod 1000007), R).
% pl-gmp.c mp_cleanup, mp_free: a big intermediate of an evaluation that raised is dropped; the next evaluation is not affected.
t_bigraise(R) :-
    catch(( _ is 3**5000 + a ), error(type_error(T, V), _), true),
    X is 3**5000, M is X mod 1000000007,
    R = r(T, V, M).
t_bigmany(R) :-
    findall(M, ( between(1, 300, I), E is 200+I, X is 5**E, M is X mod 1009 ), Ms),
    garbage_collect,
    sum_list(Ms, S),
    length(Ms, N),
    Y is 5**250, W is Y mod 1009,
    R = r(N, S, W).
