% The rows of test_s13sg3_swipl.jl: xsd_number_string/2 and xsd_time_string/3 (packages/sgml/xsd.c), one row a line, ONE program on both sides.
t(t001, xsd_number_string(N, "0.0E0")).
t(t002, xsd_number_string(N, "-0.0E0")).
t(t003, xsd_number_string(N, "NaN")).
t(t004, xsd_number_string(N, "INF")).
t(t005, xsd_number_string(N, "-INF")).
t(t006, xsd_number_string(N, "+INF")).
t(t007, xsd_number_string(N, "1.1e2")).
t(t008, xsd_number_string(N, "42")).
t(t009, xsd_number_string(N, "-42")).
t(t010, xsd_number_string(N, "+5")).
t(t011, xsd_number_string(N, "007")).
t(t012, xsd_number_string(N, "1.5")).
t(t013, xsd_number_string(N, ".5")).
t(t014, xsd_number_string(N, "1.")).
t(t015, xsd_number_string(N, "1e5")).
t(t016, xsd_number_string(N, "123456789012345678901234567890")).
t(t017, xsd_number_string(N, "abc")).
t(t018, xsd_number_string(N, "")).
t(t019, xsd_number_string(N, "1e")).
t(t020, xsd_number_string(N, "e5")).
t(t021, xsd_number_string(N, "1.2.3")).
t(t022, xsd_number_string(N, "--1")).
t(t023, xsd_number_string(N, ".")).
t(t024, xsd_number_string(N, "+")).
t(t025, xsd_number_string(N, "NaNx")).
t(t026, xsd_number_string(N, " 1")).
t(t027, xsd_number_string(N, "1 ")).
t(t028, xsd_number_string(N, "1e+")).
t(t029, xsd_number_string(N, '3.25')).
t(t030, xsd_number_string(N, [0'1, 0'2])).
t(t031, xsd_number_string(5, "5")).
t(t032, xsd_number_string(6, "5")).
t(t033, xsd_number_string(1.0, S)).
t(t034, xsd_number_string(-1.0, S)).
t(t035, xsd_number_string(0.0, S)).
t(t036, xsd_number_string(-0.0, S)).
t(t037, xsd_number_string(100.0, S)).
t(t038, xsd_number_string(110.0, S)).
t(t039, xsd_number_string(1.5, S)).
t(t040, xsd_number_string(-12345.678, S)).
t(t041, xsd_number_string(0.5, S)).
t(t042, xsd_number_string(0.001, S)).
t(t043, xsd_number_string(0.00123, S)).
t(t044, xsd_number_string(1.5e-7, S)).
t(t045, xsd_number_string(1.0e10, S)).
t(t046, xsd_number_string(1.0e22, S)).
t(t047, xsd_number_string(1.25e300, S)).
t(t048, xsd_number_string(1.0e-300, S)).
t(t049, xsd_number_string(1.0Inf, S)).
t(t050, xsd_number_string(-1.0Inf, S)).
t(t051, xsd_number_string(1.5NaN, S)).
t(t052, xsd_number_string(42, S)).
t(t053, xsd_number_string(-7, S)).
t(t054, xsd_number_string(0, S)).
t(t055, xsd_number_string(123456789012345678901234567890, S)).
t(t056, xsd_number_string(N, S)).
t(t057, xsd_number_string(foo, S)).
t(t058, xsd_number_string(f(x), S)).
t(t059, xsd_number_string(N, f(x))).
t(t060, xsd_time_string(date(2016,1,30), Y, S)).
t(t061, xsd_time_string(date(-400,1,30), Y, S)).
t(t062, xsd_time_string(date(-5,1,2), Y, S)).
t(t063, xsd_time_string(date(0,1,1), Y, S)).
t(t064, xsd_time_string(date_time(2016,1,30,20,29,15), Y, S)).
t(t065, xsd_time_string(date_time(2016,1,30,20,29,15.25), Y, S)).
t(t066, xsd_time_string(date_time(2016,1,30,20,29,15,0), Y, S)).
t(t067, xsd_time_string(date_time(2016,1,30,20,29,5.456,0), Y, S)).
t(t068, xsd_time_string(date_time(2016,1,30,20,29,15,3600), Y, S)).
t(t069, xsd_time_string(date_time(2016,1,30,20,29,15.56,-5400), Y, S)).
t(t070, xsd_time_string(date_time(-2016,1,30,24,0,0), Y, S)).
t(t071, xsd_time_string(date_time(2016,1,30,24,0,0.0), Y, S)).
t(t072, xsd_time_string(time(20,29,15), Y, S)).
t(t073, xsd_time_string(time(20,29,15.75), Y, S)).
t(t074, xsd_time_string(time(1,2,3.0), Y, S)).
t(t075, xsd_time_string(time(1,2,59.99999999), Y, S)).
t(t076, xsd_time_string(year_month(2016,1), Y, S)).
t(t077, xsd_time_string(year_month(-44,3), Y, S)).
t(t078, xsd_time_string(month_day(1,30), Y, S)).
t(t079, xsd_time_string(month_day(13,99), Y, S)).
t(t080, xsd_time_string(date(2016,13,1), Y, S)).
t(t081, xsd_time_string(date(2016,0,1), Y, S)).
t(t082, xsd_time_string(date(2016,1,32), Y, S)).
t(t083, xsd_time_string(time(25,0,0), Y, S)).
t(t084, xsd_time_string(time(24,0,1), Y, S)).
t(t085, xsd_time_string(time(1,60,0), Y, S)).
t(t086, xsd_time_string(time(1,0,60), Y, S)).
t(t087, xsd_time_string(time(1,0,60.5), Y, S)).
t(t088, xsd_time_string(date_time(2016,1,30,1,2,3,50000), Y, S)).
t(t089, xsd_time_string(date(a,1,1), Y, S)).
t(t090, xsd_time_string(date(_,1,1), Y, S)).
t(t091, xsd_time_string(date(3000000000,1,1), Y, S)).
t(t092, xsd_time_string(time(1,2,a), Y, S)).
t(t093, xsd_time_string(foo(1), Y, S)).
t(t094, xsd_time_string(abc, Y, S)).
t(t095, xsd_time_string(_, Y, S)).
t(t096, xsd_time_string(2016, 'http://www.w3.org/2001/XMLSchema#gYear', S)).
t(t097, xsd_time_string(-400, 'http://www.w3.org/2001/XMLSchema#gYear', S)).
t(t098, xsd_time_string(7, 'http://www.w3.org/2001/XMLSchema#gYear', S)).
t(t099, xsd_time_string(1, 'http://www.w3.org/2001/XMLSchema#gMonth', S)).
t(t100, xsd_time_string(30, 'http://www.w3.org/2001/XMLSchema#gDay', S)).
t(t101, xsd_time_string(13, 'http://www.w3.org/2001/XMLSchema#gMonth', S)).
t(t102, xsd_time_string(32, 'http://www.w3.org/2001/XMLSchema#gDay', S)).
t(t103, xsd_time_string(0, 'http://www.w3.org/2001/XMLSchema#gDay', S)).
t(t104, xsd_time_string(5, 'http://www.w3.org/2001/XMLSchema#date', S)).
t(t105, xsd_time_string(5, 'http://www.w3.org/2001/XMLSchema#string', S)).
t(t106, xsd_time_string(5, _, S)).
t(t107, xsd_time_string(5, f(a), S)).
t(t108, xsd_time_string(date(2016,1,30), 'http://www.w3.org/2001/XMLSchema#time', S)).
t(t109, xsd_time_string(date(2016,1,30), 'http://www.w3.org/2001/XMLSchema#date', S)).
t(t110, xsd_time_string(time(1,2,3), foo, S)).
t(t111, xsd_time_string(T, Y, "2016-01-30")).
t(t112, xsd_time_string(T, Y, "-2016-01-30")).
t(t113, xsd_time_string(T, Y, "2016-01-30T20:29:15")).
t(t114, xsd_time_string(T, Y, "2016-01-30T20:29:15.25")).
t(t115, xsd_time_string(T, Y, "2016-01-30T24:00:00")).
t(t116, xsd_time_string(T, Y, "2016-01-30T20:29:15Z")).
t(t117, xsd_time_string(T, Y, "2016-01-30T20:29:15.10Z")).
t(t118, xsd_time_string(T, Y, "2016-01-30T20:29:15+01:00")).
t(t119, xsd_time_string(T, Y, "2016-01-30T20:29:15.05-05:30")).
t(t120, xsd_time_string(T, Y, "-2016-01-30T20:29:15+01:00")).
t(t121, xsd_time_string(T, Y, "2016-01-30T20:29:15+14:00")).
t(t122, xsd_time_string(T, Y, "2016-01-30T20:29:15+14:01")).
t(t123, xsd_time_string(T, Y, "2016-01-30T20:29:15+15:00")).
t(t124, xsd_time_string(T, Y, "20:29:15")).
t(t125, xsd_time_string(T, Y, "20:29:15.75")).
t(t126, xsd_time_string(T, Y, "-20:29:15")).
t(t127, xsd_time_string(T, Y, "25:00:00")).
t(t128, xsd_time_string(T, Y, "01-30")).
t(t129, xsd_time_string(T, Y, "-01-30")).
t(t130, xsd_time_string(T, Y, "13-01")).
t(t131, xsd_time_string(T, Y, "2016-01")).
t(t132, xsd_time_string(T, Y, "-2016-01")).
t(t133, xsd_time_string(T, Y, "2016-13")).
t(t134, xsd_time_string(T, Y, "2016")).
t(t135, xsd_time_string(T, Y, "-0400")).
t(t136, xsd_time_string(T, Y, "12345")).
t(t137, xsd_time_string(T, Y, "0001")).
t(t138, xsd_time_string(T, Y, "30")).
t(t139, xsd_time_string(T, Y, "-30")).
t(t140, xsd_time_string(T, Y, "2016-1-30")).
t(t141, xsd_time_string(T, Y, "2016-01-30T")).
t(t142, xsd_time_string(T, Y, "2016-01-30T20:29")).
t(t143, xsd_time_string(T, Y, "2016-01-30X")).
t(t144, xsd_time_string(T, Y, "abc")).
t(t145, xsd_time_string(T, Y, "")).
t(t146, xsd_time_string(T, Y, "20:29:15.")).
t(t147, xsd_time_string(T, Y, "2016-13-01")).
t(t148, xsd_time_string(T, Y, "2016-01-30T20:29:15+0100")).
t(t149, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#gDay', "15")).
t(t150, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#gMonth', "11")).
t(t151, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#gMonth', "13")).
t(t152, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#gDay', "40")).
t(t153, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#date', "15")).
t(t154, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#string', "15")).
t(t155, xsd_time_string(T, Y, "15")).
t(t156, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#time', "2016-01-30")).
t(t157, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#date', "20:29:15")).
t(t158, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#date', "01-30")).
t(t159, xsd_time_string(T, 'http://www.w3.org/2001/XMLSchema#date', "2016")).
t(t160, xsd_time_string(T, foo(a), "2016")).
t(t161, xsd_time_string(date(Y,M,D), T, "2016-01-30")).
t(t162, xsd_time_string(date(2000,M,D), T, "2016-01-30")).
t(t163, xsd_time_string(T, Y, '2016-01-30')).
t(t164, xsd_time_string(T, Y, f(x))).
t(t165, xsd_time_string(T, Y, 2016)).
t(t166, xsd_time_string(_, _, "999999999-01-30")).
t(t167, xsd_time_string(_, _, "1000000000-01-30")).
t(t168, xsd_time_string(_, _, "20:29:15.123456789")).
t(t169, xsd_time_string(_, _, "20:29:15.12345678987654321")).
t(t170, xsd_time_string(_, _, "20:29:15.0000000000001")).
t(t171, xsd_time_string(time(1,2,-0.0), _, _)).
t(t172, xsd_time_string(time(1,2,59.9999999999), _, _)).
t(t173, xsd_number_string(_, "++5")).
t(t174, xsd_number_string(_, "+-5")).
t(t175, xsd_number_string(12345678.0e-300, _)).
t(t176, xsd_number_string(0.000012, _)).
t(t177, xsd_number_string(N, "1\0\2")).
t(t178, xsd_number_string(N, "12\0\")).
