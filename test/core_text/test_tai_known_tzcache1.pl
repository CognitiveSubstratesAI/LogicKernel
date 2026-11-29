% ORIGINAL: a KNOWN DIFFERENCE of the kernel's TAI1 against swipl 10.1.20: TAI1-TZNAME-CACHE (test/core_text/test_tai_format_swipl.jl, third testset).
% The kernel's tz_name_as_atom keeps no cache and names the zone of the stamp being converted. Run with TZ=Europe/Amsterdam in a
% FRESH process: the kernel answers LMT then CET; swipl's answers are pinned in test_tai_known_tzcache1_swipl.out.
% test_tai_known_tzcache2.pl has the reverse order.
% the stamp with the historic LMT name first
t0(R) :- stamp_date_time(-5000000000, date(_,_,_,_,_,_,_,Z1,D1), local), stamp_date_time(2147483647, date(_,_,_,_,_,_,_,Z2,D2), local), R = Z1-D1-Z2-D2.
