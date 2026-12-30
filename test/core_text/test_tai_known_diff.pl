% ORIGINAL: the rows that once differed between the kernel's TAI1 and swipl (test/core_text/test_tai_format_swipl.jl):
% the `int` arithmetic on the date fields wraps at 32 bits, and the nanoseconds of a NaN stamp are C's `unsigned long`.
% Each `tN(R)` is one row; swipl 11.1.0's answers are in test_tai_known_diff_swipl.out, the kernel's are the same.
%   t0: date_time_stamp/2 over large hour values (the stamp, a float, is compared as integer(S))
%   t1: date_time_stamp/2 over years at the 32-bit limits
%   t2: day_of_the_week/2 over years at the 32-bit limits
%   t3, t4: stamp_date_time(NaN, D, 'UTC'): the year and zone name, and the seconds field
%   t5: format_time/3 of a month whose `tm_mon + 1` wraps
kd_res(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = error(E)).
t0(R) :- member(H, [596523, 1073741823, 1073741824, 2147483647, -2147483648]),
    kd_res(date_time_stamp(date(2000,1,1,H,0,0,0,-,-), S), R0), ( R0 == true -> I is integer(S), R = H-I ; R = H-R0 ).
t1(R) :- member(Y, [-2147483647, -2147483648, 2147483647]),
    kd_res(date_time_stamp(date(Y,1,1,0,0,0,0,-,-), S), R0), ( R0 == true -> I is integer(S), R = Y-I ; R = Y-R0 ).
t2(R) :- member(D, [date(2020,1,1), date(-2147483648,-1,12), date(-2147483648,1,1)]),
    kd_res(day_of_the_week(D, W), R0), ( R0 == true -> R = D-W ; R = D-R0 ).
t3(R) :- X is nan, stamp_date_time(X, date(Y,_,_,_,_,_,_,Z,_), 'UTC'), R = Y-Z.
t4(R) :- X is nan, stamp_date_time(X, date(_,_,_,_,_,S,_,_,_), 'UTC'), R = S.
t5(R) :- member(M, [-2147483648, 2147483647]),
    kd_res(format_time(atom(A), '%m', date(2000,M,1,0,0,0,0,-,-)), R0), ( R0 == true -> R = M-A ; R = M-R0 ).
