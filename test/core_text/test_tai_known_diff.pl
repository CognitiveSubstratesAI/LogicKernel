% ORIGINAL: the rows of the KNOWN DIFFERENCES between the kernel's TAI1 and swipl 10.1.20 (test/core_text/test_tai_format_swipl.jl, third testset).
% test/core_text/test_tai_known_diff.pl - each `tN(R)` is one row; the kernel's answers are pinned in test_tai_known_diff_kernel.out, swipl's in
% test_tai_known_diff_swipl.out (the same driver prints both). A row where the two differ is a DIVERGES named in src/os/pl-tai.jl and
% docs/architecture.md, with the swipl answer in the comment above it (the answer is swipl's C `int` wrap, not the kernel's bug).
%
% TAI1-INT32-WRAP (t0): libtai computes the hours and minutes in C `int` and wraps (gcc); the kernel does not. Values up to 596523 hours agree.
%   (the stamp, a float, is compared as integer(S))
%   t0 swipl: 596523 -> 3094167600, 1073741823 -> 946681200, 1073741824 -> 946684800, 2147483647 -> 946681200, -2147483648 -> 946684800
kd_res(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = error(E)).
% TAI1-INT32-WRAP
t0(R) :- member(H, [596523, 1073741823, 1073741824, 2147483647, -2147483648]),
    kd_res(date_time_stamp(date(2000,1,1,H,0,0,0,-,-), S), R0), ( R0 == true -> I is integer(S), R = H-I ; R = H-R0 ).
