% ORIGINAL: pl-tai.c tz_name_as_atom keeps the first name it found for standard time (`static atom_t a[2]`), and
% do_tzset runs once: run with TZ=Europe/Amsterdam in a fresh database (test/core_text/test_tai_format_swipl.jl).
% test_tai_known_tzcache2.pl has the reverse order. swipl 11.1.0's answers are in the _swipl.out, the kernel's are the same.
% the stamp with the historic LMT name first
t0(R) :- stamp_date_time(-5000000000, date(_,_,_,_,_,_,_,Z1,D1), local), stamp_date_time(2147483647, date(_,_,_,_,_,_,_,Z2,D2), local), R = Z1-D1-Z2-D2.
% a TZ set after the first use is not read: tzset ran already
t1(R) :- setenv('TZ', 'America/New_York'), stamp_date_time(0, D, local), format_time(atom(A), '%Z %z %H', 0), R = D-A.
