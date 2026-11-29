% ORIGINAL: the rows of the KNOWN DIFFERENCES between the kernel's TAI1 and swipl 10.1.20 (test/core_text/test_tai_format_swipl.jl, third testset).
% test/core_text/test_tai_known_diff.pl - each `tN(R)` is one row; the kernel's answers are pinned in test_tai_known_diff_kernel.out, swipl's in
% test_tai_known_diff_swipl.out (the same driver prints both). A row where the two differ is a DIVERGES named in src/os/pl-tai.jl and
% docs/architecture.md.
%
% TAI1-INT32-WRAP (t0-t2): the kernel does the integer arithmetic on the date fields (hour, minute, year) in `Int` (64 bits).
%   (the stamp, a float, is compared as integer(S))
%   t0: date_time_stamp/2 over large hour values
%   t1: date_time_stamp/2 over years at the 32-bit limits
%   t2: day_of_the_week/2 over years at the 32-bit limits
% TAI1-NAN-CAST (t3): stamp_date_time(NaN, D, 'UTC'): the kernel answers year 292277026596; the seconds field is not pinned:
%   only the year and the zone name are compared.
kd_res(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = error(E)).
% TAI1-INT32-WRAP
t0(R) :- member(H, [596523, 1073741823, 1073741824, 2147483647, -2147483648]),
    kd_res(date_time_stamp(date(2000,1,1,H,0,0,0,-,-), S), R0), ( R0 == true -> I is integer(S), R = H-I ; R = H-R0 ).
t1(R) :- member(Y, [-2147483647, -2147483648, 2147483647]),
    kd_res(date_time_stamp(date(Y,1,1,0,0,0,0,-,-), S), R0), ( R0 == true -> I is integer(S), R = Y-I ; R = Y-R0 ).
t2(R) :- member(D, [date(2020,1,1), date(-2147483648,-1,12), date(-2147483648,1,1)]),
    kd_res(day_of_the_week(D, W), R0), ( R0 == true -> R = D-W ; R = D-R0 ).
% TAI1-NAN-CAST: only the year agrees
t3(R) :- X is nan, stamp_date_time(X, date(Y,_,_,_,_,_,_,Z,_), 'UTC'), R = Y-Z.
