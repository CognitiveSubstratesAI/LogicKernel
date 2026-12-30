% Written by s13oddio_gen.py (seed 20261230); not edited by hand.
:- style_check(-singleton).
seq(3001, [term_to_atom(f(X, 'A', 'abc', "b c", Y, X), A)]).
seq(3002, [all(code_type(-1, to_lower(U)))]).
seq(3003, [all(sub_string("-12.5e3", B, L, A, _))]).
seq(3004, [collation_key('-12.5e3', K)]).
seq(3005, [all(text_concat('\'1\x2160\', Y, '\xc9\\xa\\x0\'))]).
seq(3006, [format_atom_('~50f', [], A)]).
seq(3007, [term_to_atom(f(X, 'A', '\x9\\\Ab\\Z', "b c", Y, X), A)]).
seq(3008, [all(string_concat('f(X, "y")', 1r3, -7))]).
seq(3009, [number_codes(N, "12.")]).
seq(3010, [string_lower("", a)]).
seq(3011, [all(string_concat(X, Y, [39,113,39]))]).
seq(3012, [all(atom_concat('\x301\\x660\1\x0\\xff21\', Y, '0bA'))]).
seq(3013, [string_codes(S, '\x130\b\xb5\\x212a\\x1c5\\x1f600\\xfb01\')]).
seq(3014, [split_string([64257,8232], "", "", L)]).
seq(3015, [split_string('a.\xa\\xa\ ', ",", "", L)]).
seq(3016, [all(sub_string(".b\\", 3, -1, 3, _))]).
seq(3017, [format_atom_('~w-~q', [1,_], A)]).
seq(3018, [atom_number(A, 12)]).
seq(3019, [term_string(T, 'a1\xa\')]).
seq(3020, [split_string(T, " ", "ab", L)]).
seq(3021, [all(char_type('\x2000\', lower))]).
seq(3022, [number_codes(99999999999999999999, L)]).
seq(3023, [split_string([10,48,48,46,39], "f(X, \"y\")", "\s\t\n", L)]).
seq(3024, [term_string(T, 'f(,)', [variable_names(V)])]).
seq(3025, [all(sub_string([1114112], 1, -1, -1, 1))]).
seq(3026, [number_string(N, "2r4")]).
seq(3027, [atomic_list_concat(L, ' ', '-12.5e3')]).
seq(3028, [upcase_atom('\xe9\\xff\\xe9\\\Z\x660\', a)]).
seq(3029, [compare(O, '\xfb01\\x2028\b', _)]).
seq(3030, [all(char_type('\x29f98\', alnum))]).
seq(3031, [all(sub_atom(99999999999999999999, 5, 0, 5, _))]).
seq(3032, [atom_length("1\xa\b", _)]).
seq(3033, [term_to_atom(T, '- (1)')]).
seq(3034, [atomic_list_concat(L, ".", [98,49,98,32,65,32,39])]).
seq(3035, [format_atom_('~8r', ["xy",[quoted(true)],99999999999999999999], A)]).
seq(3036, [split_string('abab', "1", "\s\t\n", L)]).
seq(3037, [format_atom_('~p', [3.5], A)]).
seq(3038, [all(sub_string(',', -1, 5, 1, _))]).
seq(3039, [atom_to_term('foo(', T, B)]).
seq(3040, [all(char_type('\x2170\', alpha))]).
seq(3041, [atom_codes(1.5, L)]).
seq(3042, [atomic_list_concat([[97,98,97,98]], -, R)]).
seq(3043, [split_string(1r3, ".", " ", L)]).
seq(3044, [all(code_type(19968, prolog_symbol))]).
seq(3045, [compare(O, 1.5, 1.5)]).
seq(3046, [all(sub_atom('hello world', 3, 1, 5, _))]).
seq(3047, [format_atom_('~z', [1r3,"xy"], A)]).
seq(3048, [atomic_list_concat(["1",_], R)]).
seq(3049, [all(code_type(65343, graph))]).
seq(3050, [term_string(f('$VAR'(3), 123, - 1, -(1), [a|T]), A)]).
seq(3051, [all(text_concat("\x4e2d\b\x85\\x212a\-Z", 'Z b\'.b', "b\\ \\\xa\1"))]).
seq(3052, [name(N, "A b")]).
seq(3053, [term_string(f('$VAR'(3), ' 0', - 1, -(1), [a|T]), A)]).
seq(3054, [all(text_concat("a.b.c", [49], Z))]).
seq(3055, [split_string([], "/", "", L)]).
seq(3056, [collation_key(1.5, K)]).
seq(3057, [all(sub_atom('\'\xa\ .A A', B, L, A, _))]).
seq(3058, [collation_key('a.b.c', K)]).
seq(3059, [all(string_concat([32,97,95], Y, ""))]).
seq(3060, [split_string(99999999999999999999, _, " ", L)]).
seq(3061, [format_atom_('~c', [], A)]).
seq(3062, [all(code_type(a, prolog_identifier_continue))]).
seq(3063, [term_to_atom(f(X, 'A', 'abc', "b c", Y, X), A)]).
seq(3064, [collation_key("\xa0\", K)]).
seq(3065, [string_upper('\x9\\x9\\x9\1ZA', _)]).
seq(3066, [atomic_list_concat(L, ',', '\x3a3\\xfb01\')]).
seq(3067, [split_string("A\\", "/", "", L)]).
seq(3068, [format_atom_('~3e', [1r3,1r3], A)]).
seq(3069, [all(sub_string(['\'','q','\''], B, L, A, _))]).
seq(3070, [all(sub_atom("/path/to/x.pl", B, L, A, ""))]).
seq(3071, [all(string_concat(-7, [128512,304,10,10,931,92,65], '-bb\xa\\xc9\\'\xa\'))]).
seq(3072, [term_to_atom(N, '/**/3')]).
seq(3073, [all(atom_concat('\x9\', 1r3, 'Z00\xa\.\''))]).
seq(3074, [term_to_atom(f(X, 'A', '\xc9\ .\x4e2d\', "b c", Y, X), A)]).
seq(3075, [number_codes(N, "-  3")]).
seq(3076, [atom_number(A, _)]).
seq(3077, [name(N, "f(X, \"y\")")]).
seq(3078, [all(char_type('\x2460\', graph))]).
seq(3079, [collation_key('\x130\', K)]).
seq(3080, [all(code_type(120120, digit))]).
seq(3081, [term_string(T, '"str" - 0''a', [variable_names(V)])]).
seq(3082, [all(sub_atom('[]', -1, 1, 0, a))]).
seq(3083, [all(char_type('\x3d2\', paren(C)))]).
seq(3084, [all(code_type(5760, csymf))]).
seq(3085, [all(sub_atom("Z", 2, _, -1, '0'))]).
seq(3086, [split_string(['a','b','a','b'], "\\\x9\", "ab", L)]).
seq(3087, [read_term_from_atom('\\\x212a\', T, _)]).
seq(3088, [all(string_concat(X, 'abab', 'abc'))]).
seq(3089, [string("X_1")]).
seq(3090, [all(code_type(123, prolog_symbol))]).
seq(3091, [number_string(N, "abc")]).
seq(3092, [all(char_type('\x232ba\', upper(L)))]).
seq(3093, [compare(O, "\x17f\-+\xe9\\xdf\ ", '\x9\\x9\')]).
seq(3094, [all(char_type('\xe0\', graph))]).
seq(3095, [all(sub_string("aaa", 1, 100, 3, _))]).
seq(3096, [atomic_list_concat(L, 1, '.\xa\\\ ')]).
seq(3097, [atomic_list_concat([1], R)]).
seq(3098, [all(sub_atom('abab', 5, 100, 0, _))]).
seq(3099, [atom_chars(1.0e10, L)]).
seq(3100, [read_term_from_atom('-12.5e3', T, _)]).
seq(3101, [format_atom_('~*c', [], A)]).
seq(3102, [all(code_type(920, quote))]).
seq(3103, [all(sub_atom('Z  ', 2, 0, 5, _))]).
seq(3104, [all(code_type(710, upper(L)))]).
seq(3105, [term_string(T, '[1,2|T]')]).
seq(3106, [compare(O, "  A\x9\__A", '.A.\'A')]).
seq(3107, [all(text_concat(X, "'q'", []))]).
seq(3108, [compare(O, 1.5, 'abab')]).
seq(3109, [term_string(T, '[1,2|T]', [variable_names(V)])]).
seq(3110, [all(char_type(ab, prolog_atom_start))]).
seq(3111, [all(string_concat(X, "X_1", '0a'))]).
seq(3112, [format_atom_('~3c', [99999999999999999999,'\x4e2d\','A b'], A)]).
seq(3113, [atom_length(['Z',' '], 3)]).
seq(3114, [atomic_list_concat(L, ".", "-12.5e3")]).
seq(3115, [upcase_atom(1.5, a)]).
seq(3116, [term_to_atom(f(X, 'A', "\xa\Z", "b c", Y, X), A)]).
seq(3117, [all(sub_string(1.5, 1, 5, 2, _))]).
seq(3118, [all(code_type(95045, prolog_var_start))]).
seq(3119, [compare(O, [1114112], [])]).
seq(3120, [atomic_list_concat(L, ' ', {})]).
seq(3121, [atomic_list_concat(L, ab, [1,a])]).
seq(3122, [all(sub_string('0', 0, 2, -1, '1A\''))]).
seq(3123, [atom_number(A, 12)]).
seq(3124, [collation_key("\xa\.a'", K)]).
seq(3125, [all(code_type(8233, newline))]).
seq(3126, [atomic_list_concat([1,"0x1A",1], R)]).
seq(3127, [split_string('1Z\x9\', ",", " ", L)]).
seq(3128, [atom_to_term('{x,y}', T, B)]).
seq(3129, [term_to_atom(N, '-1.5NaN')]).
seq(3130, [collation_key([-1], K)]).
seq(3131, [all(sub_atom('\'', 2, _, 5, _))]).
seq(3132, [compare(O, "b A", 123)]).
seq(3133, [term_to_atom(T, '{x,y}')]).
seq(3134, [all(char_type('\x24b6\', cntrl))]).
seq(3135, [atomic_list_concat([f(x),_,f(x),f(x)], R)]).
seq(3136, [format_atom_('~a', [], A)]).
seq(3137, [all(char_type(117717, upper))]).
seq(3138, [name(N, "ZbaAb1 ")]).
seq(3139, [upcase_atom("abab", _)]).
seq(3140, [atomic_list_concat(L, ab, "  pad  ")]).
seq(3141, [collation_key('b\x9\1 ', K)]).
seq(3142, [atomic_list_concat(L, ".", '\'q\'')]).
seq(3143, [all(char_type('\xff10\', alpha))]).
seq(3144, [char_code(C, 6158)]).
seq(3145, [term_string(T, 'f(,)')]).
seq(3146, [split_string("", "ab", "", L)]).
seq(3147, [downcase_atom(['a','b','c'], _)]).
seq(3148, [format_atom_('~t~2f~t~9||', [], A)]).
seq(3149, [downcase_atom(" \xa\\\\\Z", _)]).
seq(3150, [term_string(f('$VAR'(3), '[]', - 1, -(1), [a|T]), A)]).
seq(3151, [all(char_type('\x659c\', alpha))]).
seq(3152, [all(code_type(57, alpha))]).
seq(3153, [all(char_type('\x2158b\', to_lower(U)))]).
seq(3154, [split_string("0\x2160\\x660\\x2160\\xa0\-", " ", "abab", L)]).
seq(3155, [all(string_concat('abab', ['\x2160\'], Z))]).
seq(3156, [split_string(['Z','\xa\','1','\''], "/", "", L)]).
seq(3157, [compare(O, '0aZ', '')]).
seq(3158, [all(code_type('\x1c4\', digit(16)))]).
seq(3159, [all(sub_atom('-12.5e3', 0, 0, 100, 1))]).
seq(3160, [compare(O, 'A ', 'abc')]).
seq(3161, [split_string('\x1c5\A\x1c5\', ".", " ", L)]).
seq(3162, [atomic_list_concat(['-12.5e3',1], '\xff21\', R)]).
seq(3163, [string_upper(123, _)]).
seq(3164, [all(code_type(8203, to_lower(U)))]).
seq(3165, [all(code_type(12295, graph))]).
seq(3166, [atom_to_term('_G1+_', T, B)]).
seq(3167, [all(char_type('\xab\', alpha))]).
seq(3168, [atom_to_term('a + b * c', T, B)]).
seq(3169, [number_string(N, "123456789012345678901234567890")]).
seq(3170, [atomic_list_concat([a], 'aaa', R)]).
seq(3171, [split_string([32,32,112,97,100,32,32], "ab", "", L)]).
seq(3172, [format_atom_('~i~a', [], A)]).
seq(3173, [compare(O, "hello world", "\x2160\.\x2028\\x3a3\")]).
seq(3174, [all(char_type('_', end_of_line))]).
seq(3175, [format_atom_('~', [99999999999999999999,1,1r3], A)]).
seq(3176, [atomic_list_concat([_,1,[32,32,112,97,100,32,32],f(x)], '', R)]).
seq(3177, [all(sub_string("hello world", 5, _, 3, '\xfb01\\\\xff\'))]).
seq(3178, [number_codes(N, "/**/3")]).
seq(3179, [string_lower(['\x660\','\xb5\','\x1f600\'], abc)]).
seq(3180, [atom_number(A, _)]).
seq(3181, [all(string_concat(-7, "aaa", '-12.5e3'))]).
seq(3182, [split_string('\xdf\ +\xe9\\xff21\+', " ", "ab", L)]).
seq(3183, [all(atom_concat(X, Y, '\'q\''))]).
seq(3184, [atomic_list_concat([f(x),f(x)], R)]).
seq(3185, [all(sub_string("", B, L, A, _))]).
seq(3186, [all(string_concat({}, "abab", Z))]).
seq(3187, [all(text_concat('  pad  ', '\xa\b ', [201,931,1632,383]))]).
seq(3188, [atomic_list_concat(L, 1, "\\b")]).
seq(3189, [all(sub_atom("  pad  ", 0, 3, 1, _))]).
seq(3190, [term_string(T, 'foo(', [variable_names(V)])]).
seq(3191, [collation_key("0'", K)]).
seq(3192, [format_atom_('~8r', [write(z),1r3,99999999999999999999], A)]).
seq(3193, [all(code_type(170, prolog_atom_start))]).
seq(3194, [all(char_type('\x345\', to_lower(U)))]).
seq(3195, [atomic_list_concat([_], '', R)]).
seq(3196, [split_string('\'Z0Z', _, "\s\t\n", L)]).
seq(3197, [all(char_type('\xfeff\', thousands_sep))]).
seq(3198, [atomic_list_concat(L, ' ', '\xa\Z.\\')]).
seq(3199, [all(string_code(100, "", C))]).
seq(3200, [upcase_atom([], a)]).
seq(3201, [string_lower('\'q\'', _)]).
seq(3202, [all(code_type(688, alpha))]).
seq(3203, [split_string([48,223,45,383,769], ",", "", L)]).
seq(3204, [term_to_atom(T, 'foo(')]).
seq(3205, [atomic_list_concat([f(x)], -, R)]).
seq(3206, [all(code_type(247, alpha))]).
seq(3207, [all(code_type(920, prolog_atom_start))]).
seq(3208, [all(sub_atom([39,98,92,48], 5, _, 0, '\x1c5\'))]).
seq(3209, [compare(O, 123, [1,a])]).
seq(3210, [all(char_type('\xff5f\', space))]).
seq(3211, [all(sub_string("0x1A", _, 100, 2, _))]).
seq(3212, [atomic_list_concat(L, ' ', 'A\xa\a\'b')]).
seq(3213, [split_string('hello world', "ab", "\s\t\n", L)]).
seq(3214, [collation_key([181,1632], K)]).
seq(3215, [atomics_to_string([99999999999999999999, "0+\xa0\\x4e2d\\x85\"], S)]).
seq(3216, [atomic_list_concat(L, ".", [223,48,49,98,44,92,383])]).
seq(3217, [atomic_list_concat(["1",[181],f(x),f(x)], 'a.b.c', R)]).
seq(3218, [atomic_list_concat([], -, R)]).
seq(3219, [split_string(['h','e','l','l','o',' ','w','o','r','l','d'], "ab", "\x9\Z", L)]).
seq(3220, [all(sub_atom('_ ', -1, 100, -1, _))]).
seq(3221, [all(text_concat(X, Y, [10,10,9]))]).
seq(3222, [split_string([49], "/", "\s\t\n", L)]).
seq(3223, [compare(O, "A'_A\\", ['A','a','\x212a\','\x9\','\x660\','\x3c2\','\''])]).
seq(3224, [all(code_type('[', alpha))]).
seq(3225, [all(code_type(44, digit(10)))]).
seq(3226, [split_string(T, _, " ", L)]).
seq(3227, [compare(O, 1.0e10, [97,44,98,44,44,99])]).
seq(3228, [atomic_list_concat(["aaa",a,a,[97,44,98,44,44,99]], R)]).
seq(3229, [all(char_type('\xa9\', csymf))]).
seq(3230, [atomic_list_concat(L, 'X_1', '+\\\'b\xff\Z')]).
seq(3231, [all(char_type(ab, lower))]).
seq(3232, [all(string_concat('a\x301\', [1114112], Z))]).
seq(3233, [all(string_concat(123, ['X','_','1'], 'aaa'))]).
seq(3234, [all(code_type(55296, prolog_var_start))]).
seq(3235, [all(char_type('z', punct))]).
seq(3236, [all(sub_atom("0ab .'", B, L, A, _))]).
seq(3237, [format_atom_('~t~2f~t~9||', ['\x4e2d\',1], A)]).
seq(3238, [format_atom_('~`-t~8||', ["xy"], A)]).
seq(3239, [compare(O, 123, '  pad  ')]).
seq(3240, [string_lower('\\0a\\\x9\\\', abc)]).
seq(3241, [number_string(N, "12")]).
seq(3242, [all(atom_concat(X, '\xa\AA\x9\a', 'A'))]).
seq(3243, [number_string(N, "1.8e308")]).
seq(3244, [format_atom_('~*c', [], A)]).
seq(3245, [all(sub_string('', -1, _, _, a))]).
seq(3246, [all(char_type(8232, white))]).
seq(3247, [term_to_atom(T, 'foo(')]).
seq(3248, [format_atom_('~?', [3.5,3,a], A)]).
seq(3249, [atomic_list_concat(L, '1 ', 1r3)]).
seq(3250, [string_upper('  pad  ', 3)]).
seq(3251, [all(code_type(-1, newline))]).
seq(3252, [all(code_type(8287, graph))]).
seq(3253, [compare(O, "A_+\xe9\\x301\\x17f\", "f(X, \"y\")")]).
seq(3254, [number_codes(12, L)]).
seq(3255, [atomic_list_concat(L, ".", 1.0e10)]).
seq(3256, [atom_length('  pad  ', a)]).
seq(3257, [all(char_type('\x2fe3c\', xdigit(W)))]).
seq(3258, [term_to_atom(T, 'a. b')]).
seq(3259, [all(code_type(1024, lower))]).
seq(3260, [split_string('\'q\'', ",", "\s\t\n", L)]).
seq(3261, [all(code_type(58, decimal_point))]).
seq(3262, [all(sub_atom('a.Z', B, L, A, "1'"))]).
seq(3263, [atom_number(A, 1.5)]).
seq(3264, [all(sub_atom('[]', 100, 1, 3, 1))]).
seq(3265, [char_code(C, a)]).
seq(3266, [all(code_type(768, alpha))]).
seq(3267, [term_to_atom(f(X, 'A', [], "b c", Y, X), A)]).
seq(3268, [compare(O, '_\xa\ ', "")]).
seq(3269, [all(char_type('\xff\', csymf))]).
seq(3270, [format_atom_('~8r', ["xy",1r3,3], A)]).
seq(3271, [all(sub_atom('b\xff\b\xb5\', 0, -1, -1, 1))]).
seq(3272, [atom_length([-1], _)]).
seq(3273, [all(atom_concat({}, [a|_], "0x1A"))]).
seq(3274, [all(char_type('\x200c\', digit(16)))]).
seq(3275, [split_string("\xe9\Z", " ", "", L)]).
seq(3276, [all(sub_atom('\'q\'', B, L, A, "\x660\"))]).
seq(3277, [number_codes(1r3, L)]).
seq(3278, [all(sub_string(' A', 1, 1, 2, _))]).
seq(3279, [atom_number(A, a)]).
seq(3280, [all(char_type('\x966\', quote))]).
seq(3281, [upcase_atom(1r3, 3)]).
seq(3282, [all(atom_concat(X, Y, "1'_ "))]).
seq(3283, [all(char_type('\x1f130\', upper(L)))]).
seq(3284, [atomic_list_concat([a,1,_], R)]).
seq(3285, [upcase_atom('\\\x4e2d\\x4e2d\\x1c5\\xc9\\x130\', _)]).
seq(3286, [split_string(',b\x1c5\a\x85\\xc9\\xa0\', "", " ", L)]).
seq(3287, [compare(O, [39,113,39], '0x1A')]).
seq(3288, [all(code_type(-1, prolog_symbol))]).
seq(3289, [split_string(1.0e10, " ", "", L)]).
seq(3290, [format_atom_('~t~a~t~11+|', [], A)]).
seq(3291, [all(atom_concat('\x17f\\xfb01\\xfb01\\x1c5\\x17f\\x660\', Y, " '.  '"))]).
seq(3292, [all(sub_atom('a.b.c', 1, 2, _, _))]).
seq(3293, [read_term_from_atom('\'', T, _)]).
seq(3294, [format_atom_('~`-t~8||', [3,3.5], A)]).
seq(3295, [format_atom_('~W', [_,3.5,[104,105]], A)]).
seq(3296, [term_string(f('$VAR'(3), 'a.b.c', - 1, -(1), [a|T]), A)]).
seq(3297, [all(code_type(962, decimal_point))]).
seq(3298, [compare(O, ['+','b',' ','-',' '], '\xc9\b\x2028\ ')]).
seq(3299, [all(code_type('(', prolog_var_start))]).
seq(3300, [all(atom_concat('', Y, ['\xb5\','\x2160\','\x1f600\','\x2160\']))]).
seq(3301, [all(text_concat(f(a), Y, "\xc9\\x4e2d\\\"))]).
seq(3302, [split_string(123, " ", "ab", L)]).
seq(3303, [number_string(N, "16'FF'")]).
seq(3304, [char_code(C, a)]).
seq(3305, [all(sub_atom([48,64257,304,201,255,32], 5, 1, 5, a))]).
seq(3306, [collation_key([1,a], K)]).
seq(3307, [split_string("\xe9\\x9\\x301\-\xff21\", ".", " ", L)]).
seq(3308, [number_codes(N, "1e5")]).
seq(3309, [string_lower("  pad  ", a)]).
seq(3310, [atomic_list_concat(L, '', [1114112])]).
seq(3311, [all(string_code(100, [], C))]).
seq(3312, [all(sub_atom(-7, 1, 100, _, _))]).
seq(3313, [all(code_type('\xb468\', digit(W,16)))]).
seq(3314, [atom_chars(f(a), L)]).
seq(3315, [all(code_type(224, lower))]).
seq(3316, [compare(O, [-1], "")]).
seq(3317, [term_to_atom(N, '12.')]).
seq(3318, [atomic_list_concat(L, 1, 123)]).
seq(3319, [split_string(' Z', "", "", L)]).
seq(3320, [format_atom_('~r', [-1234567,"xy",3.5], A)]).
seq(3321, [upcase_atom([1114112], _)]).
seq(3322, [all(sub_atom(' ', 3, 2, -1, ' \x3c2\'))]).
seq(3323, [split_string('a.b.c', ",", "\s\t\n", L)]).
seq(3324, [all(sub_atom('[]', 2, 3, 2, _))]).
seq(3325, [term_string(T, 'f(X, Y, X)')]).
seq(3326, [all(sub_string('  pad  ', -1, 0, _, _))]).
seq(3327, [compare(O, '/path/to/x.pl', 'aaa')]).
seq(3328, [atomic_list_concat([_], -, R)]).
seq(3329, [normalize_space(atom(A), ['+','\xff\','\x2028\'])]).
seq(3330, [split_string([-1], _, "", L)]).
seq(3331, [atomic_list_concat([1,f(x)], R)]).
seq(3332, [split_string('Z', "ab", "hello world", L)]).
seq(3333, [string_upper('\x301\\x0\', a)]).
seq(3334, [all(char_type('\xb9\', digit(10)))]).
seq(3335, [atomic_list_concat(L, 1, "\xb5\\x1f600\")]).
seq(3336, [all(string_concat(X, Y, [' ','a','Z','a','_','\x9\']))]).
seq(3337, [all(string_concat({}, Y, -7))]).
seq(3338, [collation_key(123, K)]).
seq(3339, [all(sub_string('\x2028\\x0\\xff\\\0A0', 0, -1, 2, _))]).
seq(3340, [format_atom_('~16R', [a,[104,105]], A)]).
seq(3341, [string_length('', abc)]).
seq(3342, [atomic_list_concat([_,_,_], R)]).
seq(3343, [all(text_concat(X, "\xa\b\xa\\\1''", '-12.5e3'))]).
seq(3344, [all(char_type('\xe0\', csymf))]).
seq(3345, [format_atom_('~t~w~10||', [], A)]).
seq(3346, [all(sub_atom('a\xa\\'', B, L, A, "aaa"))]).
seq(3347, [format_atom_('~16R', [99999999999999999999], A)]).
seq(3348, [string_length(['\xfb01\',' ',',','\xe9\','\xa0\','\x2028\'], _)]).
seq(3349, [format_atom_('~t~2f~t~9||', [3,'\x4e2d\'], A)]).
seq(3350, [term_to_atom(N, '0o17')]).
seq(3351, [all(code_type(127280, prolog_atom_start))]).
seq(3352, [compare(O, 1r3, [a|_])]).
seq(3353, [all(char_type('\x1f130\', prolog_var_start))]).
seq(3354, [split_string([' ',' ','p','a','d',' ',' '], "/", "\s\t\n", L)]).
seq(3355, [term_to_atom(N, '1r3')]).
seq(3356, [atom_to_term('f(X, Y, X)', T, B)]).
seq(3357, [all(text_concat("'\x9\", "", Z))]).
seq(3358, [all(char_type('\x200b\', upper))]).
seq(3359, [compare(O, 'a.b.c', [a|_])]).
seq(3360, [split_string(' 1.\x9\Aa', "ab", "ab", L)]).
seq(3361, [term_to_atom(f(X, 'A', '\xfb01\b\x1c5\Z ', "b c", Y, X), A)]).
seq(3362, [atom_number(A, -0.0)]).
seq(3363, [all(text_concat(99999999999999999999, {}, Z))]).
seq(3364, [all(sub_atom(['\x212a\','0','\x301\','\\'], -1, 0, _, a))]).
seq(3365, [atomic_list_concat([], '1', R)]).
seq(3366, [all(text_concat(X, '\xa\..\xa\\\0', 1r3))]).
seq(3367, [atom_number('3 foo', N)]).
seq(3368, [all(text_concat('1', ['\x17f\','0'], ' .\x212a\\x2028\\x9\'))]).
seq(3369, [format_atom_('~d', [-1234567,'\x4e2d\',[104,105]], A)]).
seq(3370, [term_string(f('$VAR'(3), -7, - 1, -(1), [a|T]), A)]).
seq(3371, [term_string(f('$VAR'(3), _, - 1, -(1), [a|T]), A)]).
seq(3372, [split_string("abab", ".", " ", L)]).
seq(3373, [number_codes(_, L)]).
seq(3374, [atomic_list_concat(L, '', 'abab')]).
seq(3375, [all(char_type(ab, lower))]).
seq(3376, [all(char_type('\xfb00\', lower(U)))]).
seq(3377, [string_lower('', _)]).
seq(3378, [atomic_list_concat(L, '', '\xb5\1Z\xa0\\xb5\\xe9\\xc9\')]).
seq(3379, [split_string(['\\','b','_','\xb5\','\xfb01\','\x17f\'], "/", "ab", L)]).
seq(3380, [all(atom_concat(X, Y, "\x660\\x4e2d\"))]).
seq(3381, [all(atom_concat("abab", Y, "bZ A\\ab"))]).
seq(3382, [format_atom_('~50f', [[quoted(true)],a,_], A)]).
seq(3383, [atomic_list_concat([a,a,_,_], R)]).
seq(3384, [split_string('_Z\x9\a', ".", "ab", L)]).
seq(3385, [atomic_list_concat(["1 bb",a], -, R)]).
seq(3386, [atomic_list_concat(L, ',', 'hello world')]).
seq(3387, [number_codes(99999999999999999999, L)]).
seq(3388, [all(atom_concat(' \x9\ ', '\xc9\\x0\1', [a|_]))]).
seq(3389, [all(code_type(174602, prolog_identifier_continue))]).
seq(3390, [all(atom_concat(X, [44,92,160], [a|_]))]).
seq(3391, [all(char_type('\x73b5\', digit(W)))]).
seq(3392, [all(code_type(710, paren(C)))]).
seq(3393, [atomic_list_concat(L, ab, 99999999999999999999)]).
seq(3394, [number_string(N, "1e5")]).
seq(3395, [string_chars('\\', L)]).
seq(3396, [all(sub_string(99999999999999999999, B, L, A, a))]).
seq(3397, [split_string('\xdf\-A\x301\\x4e2d\A', "/", " ", L)]).
seq(3398, [term_to_atom(f(X, 'A', "0 0", "b c", Y, X), A)]).
seq(3399, [term_to_atom(f(X, 'A', 1.0e10, "b c", Y, X), A)]).
seq(3400, [split_string('\x17f\\x2160\\\\x3c2\\x0\', "ab", "Z", L)]).
seq(3401, [atomic_list_concat(L, ' ', [1,a])]).
seq(3402, [all(sub_string('', 3, 100, 2, _))]).
seq(3403, [all(atom_concat("0x1A", [1,a], Z))]).
seq(3404, [all(string_concat('', Y, '\x301\'))]).
seq(3405, [all(text_concat(X, ['a','.','b','.','c'], 'f(X, "y")'))]).
seq(3406, [all(sub_string(1.5, 3, -1, _, a))]).
seq(3407, [all(sub_atom([], B, L, A, 'X_1'))]).
seq(3408, [all(sub_atom("hello world", 0, 100, 100, _))]).
seq(3409, [compare(O, "\x1f600\',\x212a\A\xff\\x130\", '\x2028\\x1c5\\'\x3a3\Z\x212a\\xdf\')]).
seq(3410, [all(sub_atom("", B, L, A, _))]).
seq(3411, [all(code_type(8287, thousands_sep))]).
seq(3412, [split_string('\\.\\b.', "/", "0x1A", L)]).
seq(3413, [split_string('\x9\\x9\A.', "", " ", L)]).
seq(3414, [all(code_type(66303, newline))]).
seq(3415, [char_code(C, a)]).
seq(3416, [atomics_to_string(['  pad  ', ''], S)]).
seq(3417, [all(sub_string({}, -1, -1, _, ''))]).
seq(3418, [split_string('[]', "\x3c2\\x85\", "ab", L)]).
seq(3419, [string_lower([-1], _)]).
seq(3420, [split_string('-12.5e3', "/", "", L)]).
seq(3421, [collation_key(['0','x','1','A'], K)]).
seq(3422, [split_string(['.'], " ", " ", L)]).
seq(3423, [split_string(-7, "", "", L)]).
seq(3424, [atom_to_term('"str" - 0''a', T, B)]).
seq(3425, [all(sub_string([102,40,88,44,32,34,121,34,41], -1, 0, -1, "a.b.c"))]).
seq(3426, [split_string("a.\xa\", "", " ", L)]).
seq(3427, [term_to_atom(T, "X = 'A b'")]).
seq(3428, [all(atom_concat('', Y, ""))]).
seq(3429, [all(code_type(96, code(K)))]).
seq(3430, [atom_to_term('f(X, Y, X)', T, B)]).
seq(3431, [all(char_type('\x1c4\', ascii))]).
seq(3432, [split_string(T, ".", "Z", L)]).
seq(3433, [format_atom_('~3c', ["xy",[104,105]], A)]).
seq(3434, [atomic_list_concat(L, ab, '  pad  ')]).
seq(3435, [collation_key(['\x3c2\'], K)]).
seq(3436, [format_atom_('~f', [], A)]).
seq(3437, [number_codes(1.0e-10, L)]).
seq(3438, [atomic_list_concat(['Z\x9\ bb\xa\_'], R)]).
seq(3439, [format_atom_('~W', [write(z),1], A)]).
seq(3440, [compare(O, [97,46,98,46,99], [181,1632])]).
seq(3441, [all(text_concat(X, 99999999999999999999, "a,b,,c"))]).
seq(3442, [format_atom_('~@', ['A b',[quoted(true)]], A)]).
seq(3443, [all(string_concat(X, '\'q\'', 99999999999999999999))]).
seq(3444, [atom_to_term('- (1)', T, B)]).
seq(3445, [all(sub_atom('a.b.c', _, -1, 3, 1))]).
seq(3446, [all(char_type('\xf3a8\', lower(U)))]).
seq(3447, [atom_number(A, _)]).
seq(3448, [all(atom_concat('bA .', Y, "\x9\"))]).
seq(3449, [compare(O, '', [97,49,49,90,90,48])]).
seq(3450, [term_to_atom(T, '"str" - 0''a')]).
seq(3451, [format_atom_('~g', [[quoted(true)]], A)]).
seq(3452, [split_string([64257,98,95,8544,769], "/", "ab", L)]).
seq(3453, [split_string('a,b,,c', " ", "ab", L)]).
seq(3454, [number_codes(-0.0, L)]).
seq(3455, [atom_chars("'q'", L)]).
seq(3456, [all(code_type(118146, digit(16)))]).
seq(3457, [char_code(C, -1)]).
seq(3458, [format_atom_('~t~a~t~11+|', [1], A)]).
seq(3459, [all(string_concat('\x212a\\x85\b.', '/path/to/x.pl', ''))]).
seq(3460, [term_string(f('$VAR'(3), '\x301\__b\x4e2d\\x3a3\-', - 1, -(1), [a|T]), A)]).
seq(3461, [split_string('', "", "f(X, \"y\")", L)]).
seq(3462, [all(sub_string('\xff\', B, L, A, 1))]).
seq(3463, [term_string(f('$VAR'(3), [1,a], - 1, -(1), [a|T]), A)]).
seq(3464, [all(code_type(128512, decimal_point))]).
seq(3465, [split_string(99999999999999999999, ",", "\s\t\n", L)]).
seq(3466, [split_string("\x1c5\\xdf\\x660\A\x9\\x212a\", _, "\s\t\n", L)]).
seq(3467, [name(N, "\\Z 0  ")]).
seq(3468, [string_codes(S, 'abab')]).
seq(3469, [all(char_type('\x660\', digit(16)))]).
seq(3470, [all(char_type(159, upper(L)))]).
seq(3471, [string_lower("0x1A", abc)]).
seq(3472, [all(atom_concat(X, '\x130\', ['b','\x9\']))]).
seq(3473, [all(atom_concat(-7, '', [97,10,65,49]))]).
seq(3474, [atomic_list_concat(L, ' ', 1r3)]).
seq(3475, [all(char_type('\x10400\', cntrl))]).
seq(3476, [format_atom_('~s', [1,3.5,[104,105]], A)]).
seq(3477, [all(char_type(ab, csymf))]).
seq(3478, [atom_codes("'A\x9\_\\0\xa\", L)]).
seq(3479, [all(sub_string(['a','\x85\','\x4e2d\'], -1, 0, 3, 'abc'))]).
seq(3480, [text_to_string([-1], S)]).
seq(3481, [format_atom_('~d', [], A)]).
seq(3482, [atomic_list_concat(L, ab, '[]')]).
seq(3483, [all(sub_string('', _, 5, 2, 'b\''))]).
seq(3484, [split_string('\xff21\\x4e2d\b\xff\\x3c2\b', " ", "", L)]).
seq(3485, [all(sub_string(1.5, 100, 3, -1, 1))]).
seq(3486, [downcase_atom("\x85\", _)]).
seq(3487, [all(sub_atom("''ba\x9\Z1", B, L, A, '_'))]).
seq(3488, [split_string("a,b,,c", ".", "\s\t\n", L)]).
seq(3489, [split_string('0.\\\x9\\x9\', "/", "abc", L)]).
seq(3490, [collation_key('', K)]).
seq(3491, [all(string_concat(-7, 'a,b,,c', Z))]).
seq(3492, [all(string_concat('_\xa\\x9\_', Y, ['b','+',' ']))]).
seq(3493, [all(sub_atom('b0 1', B, L, A, a))]).
seq(3494, [compare(O, [], "0")]).
seq(3495, [all(char_type(95742, digit(W,16)))]).
seq(3496, [format_atom_('~z', [1], A)]).
seq(3497, [string('')]).
seq(3498, [term_string(T, '{x,y}')]).
seq(3499, [collation_key('_\'\x1c5\Z\x301\Z', K)]).
seq(3500, [all(code_type('\x2028\', prolog_atom_start))]).
seq(3501, [atomic_list_concat([1,f(x),f(x)], R)]).
seq(3502, [collation_key('hello world', K)]).
seq(3503, [upcase_atom('abab', a)]).
seq(3504, [atomic_list_concat(L, ".", [1,a])]).
seq(3505, [compare(O, '01b ', '\xff\\xdf\\x660\.+')]).
seq(3506, [all(char_type('\x180e\', xdigit(W)))]).
seq(3507, [atomic_list_concat(L, ',', "\x1f600\b")]).
seq(3508, [compare(O, 'a,b,,c', [-1])]).
seq(3509, [all(text_concat('\x1f600\\x4e2d\\xb5\a\x212a\', [102,40,88,44,32,34,121,34,41], []))]).
seq(3510, [format_atom_('~c', ['A b','A b'], A)]).
seq(3511, [split_string("0x1A", _, "ab", L)]).
seq(3512, [term_to_atom(f(X, 'A', '\xa\\x2160\\xff21\ ', "b c", Y, X), A)]).
seq(3513, [all(sub_string('abc', B, L, A, _))]).
seq(3514, [collation_key(['\x1f600\','-','\x3c2\','\x2028\','A',' ','\xff21\'], K)]).
seq(3515, [all(sub_string(['_','.'], 0, 5, 1, a))]).
seq(3516, [all(char_type(65343, prolog_var_start))]).
seq(3517, [format_atom_('~D', [], A)]).
seq(3518, [upcase_atom("a.b.c", 3)]).
seq(3519, [all(sub_string('\x212a\a\x9\\x85\\xff\', 100, 3, 5, " \x9\"))]).
seq(3520, [atomic_list_concat(L, ',', "")]).
seq(3521, [compare(O, '_\x3c2\\xdf\ a', 'abc')]).
seq(3522, [collation_key(1.5, K)]).
seq(3523, [split_string('-12.5e3', "abab", "", L)]).
seq(3524, [all(char_type('0', paren(C)))]).
seq(3525, [read_term_from_atom('', T, _)]).
seq(3526, [char_code(C, -1)]).
seq(3527, [split_string([], _, "ab", L)]).
seq(3528, [collation_key(1r3, K)]).
seq(3529, [upcase_atom("", _)]).
seq(3530, [all(atom_concat(X, Y, [1114112]))]).
seq(3531, [format_atom_('~~~n', [[104,105]], A)]).
seq(3532, [split_string("bA\xa\b ", "", "", L)]).
seq(3533, [term_to_atom(N, '1.0Inf')]).
seq(3534, [upcase_atom('\xa0\\x660\\xa0\\xe9\\x212a\\xe9\+', _)]).
seq(3535, [all(string_concat(X, Y, '+\xe9\'))]).
seq(3536, [term_to_atom(T, "X = 'A b'")]).
seq(3537, [all(sub_atom("abab", B, L, A, a))]).
seq(3538, [all(sub_atom('[]', 2, 1, 3, ''))]).
seq(3539, [atom_codes('X_1', L)]).
seq(3540, [all(code_type(452, newline))]).
seq(3541, [number_codes(N, "+12")]).
seq(3542, [format_atom_('~W', [3.5,write(z),"xy"], A)]).
seq(3543, [atomic_list_concat([1r3], R)]).
seq(3544, [all(sub_string("\x85\\xfb01\", 5, -1, 100, _))]).
seq(3545, [term_string(T, '"str" - 0''a', [variable_names(V)])]).
seq(3546, [all(char_type('\x205f\', digit(W,16)))]).
seq(3547, [split_string('1A', " ", "ab", L)]).
seq(3548, [term_to_atom(T, '_G1+_')]).
seq(3549, [atom_number('+12', N)]).
seq(3550, [term_to_atom(f(X, 'A', 'Z\x17f\\xdf\\xe9\\x9\', "b c", Y, X), A)]).
seq(3551, [split_string([], "/", " ", L)]).
seq(3552, [number_string(N, "1 000")]).
seq(3553, [term_string(f('$VAR'(3), [-1], - 1, -(1), [a|T]), A)]).
seq(3554, [all(atom_concat("/path/to/x.pl", '\x2160\\x3c2\ \xff\', Z))]).
seq(3555, [atomic_list_concat([[-1],_,-7], R)]).
seq(3556, [text_to_string(f(a), S)]).
seq(3557, [term_string(T, "b'\x2028\-")]).
seq(3558, [atomic_list_concat(L, '-12.5e3', "hello world")]).
seq(3559, [all(sub_string("/path/to/x.pl", _, 2, 3, a))]).
seq(3560, [atomic_list_concat([[-1],f(x),1], R)]).
seq(3561, [split_string([90,98], " ", "a.b.c", L)]).
seq(3562, [atomic_list_concat([], R)]).
seq(3563, [all(atom_concat(X, [1114112], '0x1A'))]).
seq(3564, [all(sub_string(99999999999999999999, 1, 1, _, ""))]).
seq(3565, [collation_key(1.0e10, K)]).
seq(3566, [normalize_space(atom(A), 1.0e10)]).
seq(3567, [split_string('   .', "ab", "\x301\", L)]).
seq(3568, [all(sub_atom([], B, L, A, ''))]).
seq(3569, [all(code_type(688, code(K)))]).
seq(3570, [text_to_string("", S)]).
seq(3571, [split_string('[]', "ab", "ab", L)]).
seq(3572, [all(code_type(1114109, digit(W,16)))]).
seq(3573, [all(code_type('\x2028\', lower(U)))]).
seq(3574, [format_atom_('~s', [], A)]).
seq(3575, [all(code_type(65533, alnum))]).
seq(3576, [format_atom_('~@', [write(z)], A)]).
seq(3577, [format_atom_('~3e', [], A)]).
seq(3578, [all(code_type(-1, prolog_symbol))]).
seq(3579, [all(atom_concat('_\x2160\\x4e2d\\x301\\xc9\\xff21\', [], Z))]).
seq(3580, [compare(O, "ZZ 0 \xa\", '\x301\\x212a\.')]).
seq(3581, [atom_number(A, -0.0)]).
seq(3582, [all(string_concat(X, [46,160], 1r3))]).
seq(3583, [all(sub_atom([], B, L, A, '\xa\ '))]).
seq(3584, [all(char_type('\xe0100\', prolog_symbol))]).
seq(3585, [atom_codes(1.5, L)]).
seq(3586, [atomics_to_string([[97,98,99], ['a','b','a','b']], S)]).
seq(3587, [term_string(T, 'f(X, "y")', [variable_names(V)])]).
seq(3588, [all(sub_atom(1.5, B, L, A, 'a,b,,c'))]).
seq(3589, [atomic_list_concat(L, ".", 'f(X, "y")')]).
seq(3590, [all(sub_string(99999999999999999999, 2, 5, 5, _))]).
seq(3591, [atom_number('0x1F', N)]).
seq(3592, [upcase_atom(' ', abc)]).
seq(3593, [atom_to_term('_G1+_', T, B)]).
seq(3594, [all(text_concat("\x0\_", [a|_], 'abc'))]).
seq(3595, [term_to_atom(T, 'a + b * c')]).
seq(3596, [all(string_concat(X, Y, "\\_'\\b"))]).
seq(3597, [split_string(['a','.','b','.','c'], ".", "ab", L)]).
seq(3598, [name(['X','_','1'], L)]).
seq(3599, [char_code(C, a)]).
seq(3600, [all(char_type('\x3000\', space))]).
seq(3601, [all(sub_atom([48,120,49,65], 100, 1, 0, "\xfb01\"))]).
seq(3602, [all(sub_atom('/path/to/x.pl', 2, 100, -1, "  "))]).
seq(3603, [all(char_type('\x435f\', space))]).
seq(3604, [all(sub_atom('0x1A', B, L, A, a))]).
seq(3605, [number_string(N, "0b102")]).
seq(3606, [number_codes(N, "2r4")]).
seq(3607, [atom_number(' 12', N)]).
seq(3608, [number_codes(1.0e-10, L)]).
seq(3609, [atom_to_term("aaa", T, B)]).
seq(3610, [atomic_list_concat([1,a,[32,32],a], R)]).
seq(3611, [format_atom_('~D', [-1234567], A)]).
seq(3612, [atom_number(A, 1.5)]).
seq(3613, [all(sub_atom('', 2, 0, _, _))]).
seq(3614, [all(text_concat(X, ['\\','Z','\xe9\','\x212a\','\x3a3\','\x3a3\'], ''))]).
seq(3615, [all(code_type(43264, end_of_line))]).
seq(3616, [format_atom_('~t~a~t~11+|', [[104,105],-1234567,a], A)]).
seq(3617, [all(char_type(ab, lower(U)))]).
seq(3618, [string_lower(',\x1f600\', 3)]).
seq(3619, [string_codes(S, [1114112])]).
seq(3620, [read_term_from_atom('', T, _)]).
seq(3621, [format_atom_('~~~n', [a,-1234567], A)]).
seq(3622, [compare(O, '\xe9\a\x660\', '\\Z\x2028\\xa0\')]).
seq(3623, [all(sub_string('a.b.c', -1, 0, _, a))]).
seq(3624, [term_string(f('$VAR'(3), "\x9\a ", - 1, -(1), [a|T]), A)]).
seq(3625, [atom_to_term('f(,)', T, B)]).
seq(3626, [split_string([45,49,50,46,53,101,51], ",", "", L)]).
seq(3627, [atomic_list_concat([], -, R)]).
seq(3628, [all(sub_string('\x301\\xff21\\x301\\x4e2d\', B, L, A, 1))]).
seq(3629, [collation_key('0 \x3a3\Z\'', K)]).
seq(3630, [atom_to_term('- (1)', T, B)]).
seq(3631, [number_string(N, "0o17")]).
seq(3632, [number_codes(N, "-  3")]).
seq(3633, [atom_to_term('f(X, Y, X)', T, B)]).
seq(3634, [all(sub_atom(99999999999999999999, B, L, A, _))]).
seq(3635, [atomic_list_concat([], R)]).
seq(3636, [all(char_type('z', paren(C)))]).
seq(3637, [all(atom_concat(X, Y, "ZZ\x3a3\\x1c5\\x4e2d\"))]).
seq(3638, [all(code_type('\x3c2\', csymf))]).
seq(3639, [all(atom_concat(X, f(a), 1.0e10))]).
seq(3640, [read_term_from_atom('abab', T, _)]).
seq(3641, [format_atom_('~a', ["xy"], A)]).
seq(3642, [format_atom_('~W', ["xy"], A)]).
seq(3643, [number_codes(N, "/**/3")]).
seq(3644, [all(sub_atom("a.b.c", B, L, A, '  pad  '))]).
seq(3645, [all(text_concat(X, ['\\','\x0\','0',' ','+'], 'X_1'))]).
seq(3646, [split_string(1.0e10, "", " ", L)]).
seq(3647, [atomic_list_concat([1], R)]).
seq(3648, [split_string("a,b,,c", _, "", L)]).
seq(3649, [format_atom_('~2d', [], A)]).
seq(3650, [split_string("\x9\\x9\b\x9\  \xa\", ".", "", L)]).
seq(3651, [all(char_type('\xffff\', alnum))]).
seq(3652, [collation_key('abab', K)]).
seq(3653, [atomic_list_concat(L, ' ', "")]).
seq(3654, [number_codes(N, "1.8e308")]).
seq(3655, [split_string(1.5, ",", "\s\t\n", L)]).
seq(3656, [atomic_list_concat([a,f(x)], '', R)]).
seq(3657, [all(char_type('\x309d\', lower))]).
seq(3658, [all(code_type(65533, digit(10)))]).
seq(3659, [all(char_type('[', end_of_line))]).
seq(3660, [format_atom_('~W', [a,_], A)]).
seq(3661, [all(sub_string("hello world", B, L, A, "'q'"))]).
seq(3662, [format_atom_('~50f', [], A)]).
seq(3663, [all(code_type(152559, prolog_identifier_continue))]).
seq(3664, [atomic_list_concat(L, ',', 'a')]).
seq(3665, [split_string(1r3, "ab", "\s\t\n", L)]).
seq(3666, [all(sub_atom({}, 3, 5, 0, _))]).
seq(3667, [atomic_list_concat(L, ab, '-')]).
seq(3668, [all(sub_string(['+','0',',','Z','a'], _, -1, 2, _))]).
seq(3669, [format_atom_('~D', [], A)]).
seq(3670, [string_codes(S, 'b')]).
seq(3671, [split_string([1,a], "/", " ", L)]).
seq(3672, [upcase_atom('.\xff\\x3c2\\x2160\\x3a3\1', abc)]).
seq(3673, [all(string_concat(X, ['X','_','1'], '\xa0\\\'))]).
seq(3674, [all(code_type(192, quote))]).
seq(3675, [all(string_concat(X, Y, "0b1"))]).
seq(3676, [atomic_list_concat(L, '\'q\'', [45,49,50,46,53,101,51])]).
seq(3677, [format_atom_('~+~w~+', [3.5], A)]).
seq(3678, [name(N, "\\1 _")]).
seq(3679, [format_atom_('~?', [_,1r3,3], A)]).
seq(3680, [number_codes(N, "0b102")]).
seq(3681, [all(string_code(2, 'aaa', C))]).
seq(3682, [term_string(T, '{x,y}')]).
seq(3683, [split_string(['a','b','c'], " ", " ", L)]).
seq(3684, [format_atom_('~d', ['A b',[104,105]], A)]).
seq(3685, [atomic_list_concat(L, _, [88,95,49])]).
seq(3686, [compare(O, "\xdf\\xfb01\\xff\\x1f600\", '')]).
seq(3687, [atom_to_term('f(X, Y, X)', T, B)]).
seq(3688, [atom_codes([97,44,98,44,44,99], L)]).
seq(3689, [collation_key('-12.5e3', K)]).
seq(3690, [all(sub_string([102,40,88,44,32,34,121,34,41], B, L, A, 1))]).
seq(3691, [all(sub_atom('\x1f600\', 2, _, 0, _))]).
seq(3692, [collation_key('', K)]).
seq(3693, [term_string(f('$VAR'(3), "", - 1, -(1), [a|T]), A)]).
seq(3694, [all(code_type(454, ascii))]).
seq(3695, [all(sub_atom([39,113,39], 1, 3, 100, _))]).
seq(3696, [all(code_type(95, upper))]).
seq(3697, [all(string_concat(X, [1114112], '\\.'))]).
seq(3698, [number_codes(1r3, L)]).
seq(3699, [collation_key([], K)]).
seq(3700, [format_atom_('~i~a', ['A b',1r3,-1234567], A)]).
seq(3701, [all(code_type(-1, prolog_atom_start))]).
seq(3702, [all(sub_atom('\xb5\1\x17f\\xfb01\', B, L, A, 'A'))]).
seq(3703, [compare(O, "", '\\1b\x3a3\\xa0\\x301\\x130\')]).
seq(3704, [all(sub_string(99999999999999999999, 0, 5, 3, a))]).
seq(3705, [atom_to_term("abab", T, B)]).
seq(3706, [atom_length("\xdf\'-0\xdf\", _)]).
seq(3707, [atomic_list_concat(L, ' ', "a,b,,c")]).
seq(3708, [term_to_atom(T, 'a + b * c')]).
seq(3709, [term_string(T, 'f(,)', [variable_names(V)])]).
seq(3710, [split_string('0x1A', "", "", L)]).
seq(3711, [all(char_type('\x20000\', lower(U)))]).
seq(3712, [all(text_concat(X, Y, [1114112]))]).
seq(3713, [all(string_concat([128512,160,8544,769,233,32], '[]', Z))]).
seq(3714, [compare(O, '\x2160\\x2028\\x2028\\x301\\x85\\x1f600\', "")]).
seq(3715, [all(sub_atom('hello world', 3, 2, 1, 'A'))]).
seq(3716, [all(char_type('\x1c6\', upper))]).
seq(3717, [term_to_atom(N, '\x663\')]).
seq(3718, [term_string(T, 'foo(')]).
seq(3719, [format_atom_('~?', [[104,105]], A)]).
seq(3720, [upcase_atom('abab', abc)]).
seq(3721, [all(atom_concat(X, Y, ''))]).
seq(3722, [all(text_concat("", [], Z))]).
seq(3723, [collation_key([1114112], K)]).
seq(3724, [string('\x85\\x212a\,\xa0\\xa0\')]).
seq(3725, [compare(O, "/path/to/x.pl", ['b','\x85\','\x660\'])]).
seq(3726, [format_atom_('~`-t~8||', ['\x4e2d\',[quoted(true)]], A)]).
seq(3727, [atomic_list_concat(L, _, "\\Z'\x9\")]).
seq(3728, [all(code_type(8203, print))]).
seq(3729, [all(sub_string("'a\x212a\.\x1c5\", 0, 0, 2, a))]).
seq(3730, [all(sub_string("1Z", 0, -1, -1, 1))]).
seq(3731, [all(char_type('\x300\', lower(U)))]).
seq(3732, [compare(O, '.\x9\', [98,97,9,92])]).
seq(3733, [split_string('\\Z\xa\Z', " ", "", L)]).
seq(3734, [split_string('a,b,,c', "", "", L)]).
seq(3735, [format_atom_('~+~w~+', [[104,105],99999999999999999999,[104,105]], A)]).
seq(3736, [compare(O, ' \x2028\', ['_','.','\\','1','\'','.'])]).
seq(3737, [term_string(T, 'f(X, Y, X)')]).
seq(3738, [all(sub_string([1114112], 2, 2, -1, _))]).
seq(3739, [all(sub_atom('-12.5e3', B, L, A, 'abc'))]).
seq(3740, [all(text_concat([], Y, {}))]).
seq(3741, [collation_key([1,a], K)]).
seq(3742, [name(N, "")]).
seq(3743, [all(string_code(100, ['1','\\'], C))]).
seq(3744, [all(char_type(9312, prolog_atom_start))]).
seq(3745, [atomic_list_concat(L, ' ', [-1])]).
seq(3746, [format_atom_('~@', [[104,105]], A)]).
seq(3747, [all(char_type('\x2260\', paren(C)))]).
seq(3748, [all(string_concat(' .', "\xa\ Z\xb5\ 1", Z))]).
seq(3749, [format_atom_('~f', [], A)]).
seq(3750, [all(atom_concat("", 99999999999999999999, Z))]).
seq(3751, [all(sub_atom('', _, 2, 3, 1))]).
seq(3752, [all(code_type(65, prolog_identifier_continue))]).
seq(3753, [compare(O, f(a), {})]).
seq(3754, [term_string(T, 'foo(', [variable_names(V)])]).
seq(3755, [collation_key("  pad  ", K)]).
seq(3756, [all(code_type(-1, csym))]).
seq(3757, [split_string('10Z \'b', _, "\s\t\n", L)]).
seq(3758, [atom_length(['\'','_','A','\\','.'], abc)]).
seq(3759, [all(code_type(12295, graph))]).
seq(3760, [collation_key([10,90,95], K)]).
seq(3761, [string_lower([92,95,92,39], _)]).
seq(3762, [split_string(1.0e10, "0\\", "ab", L)]).
seq(3763, [format_atom_('~i~a', [1,'A b'], A)]).
seq(3764, [number_string(N, "1_000")]).
seq(3765, [all(sub_string(['\xa\','1'], B, L, A, a))]).
seq(3766, [all(string_concat('\xa\\x3a3\\x301\0', Y, 'b\' \x1f600\_'))]).
seq(3767, [all(string_concat('\x3c2\\xfb01\\x301\', '0x1A', Z))]).
seq(3768, [all(char_type(65313, white))]).
seq(3769, [all(sub_atom('\xb5\\xa0\.', -1, 1, -1, 1))]).
seq(3770, [term_to_atom(f(X, 'A', [1114112], "b c", Y, X), A)]).
seq(3771, [all(code_type(305, newline))]).
seq(3772, [all(code_type(1114111, digit(10)))]).
seq(3773, [format_atom_('~*c', [write(z)], A)]).
seq(3774, [number_string(N, "1.8e308")]).
seq(3775, [all(sub_string("\\", 3, _, -1, 1))]).
seq(3776, [all(atom_concat(X, '', [1,a]))]).
seq(3777, [all(char_type(91, decimal_point))]).
seq(3778, [format_atom_('~*c', [3,[quoted(true)],'\x4e2d\'], A)]).
seq(3779, [all(sub_atom(f(a), B, L, A, 'A\xff21\\xff21\'))]).
seq(3780, [term_string(T, '"str" - 0''a')]).
seq(3781, [all(sub_atom('\xa\\xa\\'bb', B, L, A, a))]).
seq(3782, [all(atom_concat('', Y, 'abc'))]).
seq(3783, [all(sub_string(1r3, B, L, A, a))]).
seq(3784, [all(sub_string("0x1A", B, L, A, '-12.5e3'))]).
seq(3785, [atom_number('\x663\', N)]).
seq(3786, [all(sub_atom([1114112], 100, 100, _, 1))]).
seq(3787, [format_atom_('~*c', [], A)]).
seq(3788, [all(sub_atom([92,64257,95,32,160,20013,201], 100, 3, 0, _))]).
seq(3789, [collation_key("", K)]).
seq(3790, [compare(O, "\\\xe9\\xa\\x1f600\\xe9\\x3c2\\xb5\", ' aa\'\'A')]).
seq(3791, [split_string('abc', ",", "  pad  ", L)]).
seq(3792, [atomic_list_concat(L, ab, '+ 0\x301\\x4e2d\\xa\')]).
seq(3793, [atomic_list_concat([], '-12.5e3', R)]).
seq(3794, [atomics_to_string(['\xff\ \xb5\\x2160\', 1.0e10], S)]).
seq(3795, [all(code_type(-1, digit(W,16)))]).
seq(3796, [number_codes(N, "36'ZZ'")]).
seq(3797, [all(atom_concat('\x2028\Z\xc9\b', [], Z))]).
seq(3798, [all(sub_atom('\xa\\x1c5\-\x2160\+b\xff\', B, L, A, _))]).
seq(3799, [atom_length('\x130\\x2160\  ', _)]).
seq(3800, [string_codes(S, 1r3)]).
seq(3801, [term_to_atom(N, '\x663\')]).
seq(3802, [atomic_list_concat(L, 'aaa', "")]).
seq(3803, [term_string(T, 'a. b')]).
seq(3804, [term_to_atom(T, '{x,y}')]).
seq(3805, [all(atom_concat([97,97,97], "  pad  ", 99999999999999999999))]).
seq(3806, [compare(O, {}, '\xdf\\x301\_')]).
seq(3807, [atom_number(A, _)]).
seq(3808, [all(code_type(192, period))]).
seq(3809, [term_string(T, 'f(X, Y, X)', [variable_names(V)])]).
seq(3810, [all(code_type(12295, graph))]).
seq(3811, [downcase_atom('0\x1f600\\\Z.', a)]).
seq(3812, [all(char_type('\xa7\', lower))]).
seq(3813, [split_string('', " ", "/path/to/x.pl", L)]).
seq(3814, [term_string(T, 'f(X, Y, X)', [variable_names(V)])]).
seq(3815, [compare(O, "'q'", '')]).
seq(3816, [compare(O, "  pad  ", 1.5)]).
seq(3817, [atomic_list_concat([a], R)]).
seq(3818, [all(code_type(a, digit))]).
seq(3819, [all(char_type('\x10400\', graph))]).
seq(3820, [text_to_string("\x9\ Z'A\\A", S)]).
seq(3821, [all(sub_atom('', 5, 1, 3, a))]).
seq(3822, [collation_key(-7, K)]).
seq(3823, [atomic_list_concat(L, '\x660\', "")]).
seq(3824, [term_string(T, 'a + b * c')]).
seq(3825, [collation_key(['\xa\','1','.'], K)]).
seq(3826, [atomic_list_concat(['bb\\1_\x9\a'], -, R)]).
seq(3827, [upcase_atom(99999999999999999999, _)]).
seq(3828, [number_codes(1.0e22, L)]).
seq(3829, [all(code_type(255, digit(10)))]).
seq(3830, [all(string_code(5, -7, C))]).
seq(3831, [compare(O, 'a', 1.5)]).
seq(3832, [all(sub_atom('abab', 2, 5, _, _))]).
seq(3833, [term_string(T, "\x1c5\\x2160\\\\xff\,\x2160\\xa\")]).
seq(3834, [term_string(f('$VAR'(3), 1.5, - 1, -(1), [a|T]), A)]).
seq(3835, [all(sub_atom("a,b,,c", 2, 100, 1, a))]).
seq(3836, [compare(O, 'Z\\   \x9\', "")]).
seq(3837, [split_string('hello world', ".", "", L)]).
seq(3838, [atom_number('0b102', N)]).
seq(3839, [compare(O, 'Z\\', [1,a])]).
seq(3840, [all(char_type(ab, digit))]).
seq(3841, [atom_chars('', L)]).
seq(3842, [all(text_concat(X, ",\x301\\xdf\a\x2028\,", 'X_1'))]).
seq(3843, [collation_key('\x85\\x660\\x212a\\x301\.\x1c5\', K)]).
seq(3844, [all(char_type('\x2000\', upper(L)))]).
seq(3845, [all(char_type('\x1202a\', digit(16)))]).
seq(3846, [atom_number('%c\xa\3', N)]).
seq(3847, [all(sub_string(1.5, -1, 2, _, a))]).
seq(3848, [string_upper(' a\'b', 3)]).
seq(3849, [split_string("hello world", ",", "", L)]).
seq(3850, [string_lower('\xa\\\', _)]).
seq(3851, [all(char_type('\xfffd\', upper))]).
seq(3852, [number_string(N, "0.0e-400")]).
seq(3853, [atom_number('1e5', N)]).
seq(3854, [string_upper('/path/to/x.pl', abc)]).
seq(3855, [format_atom_('~*c', [a], A)]).
seq(3856, [collation_key("'_1a", K)]).
seq(3857, [all(char_type('\x203f\', space))]).
seq(3858, [format_atom_('~50f', [], A)]).
seq(3859, [all(sub_string([92,39,45,32,160,8490], 2, 1, 2, "X_1"))]).
seq(3860, [atom_length('.\x2028\\x212a\', a)]).
seq(3861, [atomic_list_concat(L, ".", 'a\x3a3\1_')]).
seq(3862, [format_atom_('~D', [1,'\x4e2d\'], A)]).
seq(3863, [format_atom_('~s', [[104,105]], A)]).
seq(3864, [all(text_concat("A\x9\\\Z\x9\.", '[]', Z))]).
seq(3865, [number_string(N, "- 3")]).
seq(3866, [split_string('\x9\1 _', ",", "  pad  ", L)]).
seq(3867, [format_atom_('~r', [1r3,[104,105],write(z)], A)]).
seq(3868, [all(sub_string("b\x1f600\.a", 2, 2, 3, _))]).
seq(3869, [term_string(f('$VAR'(3), 'a.b.c', - 1, -(1), [a|T]), A)]).
seq(3870, [collation_key('', K)]).
seq(3871, [number_codes(N, "0''")]).
seq(3872, [term_to_atom(f(X, 'A', 'Z0_.\\_', "b c", Y, X), A)]).
seq(3873, [all(sub_string('1', 2, 3, 0, _))]).
seq(3874, [atomic_list_concat(L, ' ', 'abA\\\xa\Z ')]).
seq(3875, [string_length(['A','\xff21\','\xfb01\'], _)]).
seq(3876, [term_string(T, 'f(,)', [variable_names(V)])]).
seq(3877, [string_length('[]', abc)]).
seq(3878, [atom_number(A, _)]).
seq(3879, [collation_key('0\x3c2\\\\x3c2\', K)]).
seq(3880, [all(text_concat('\xfb01\\x660\\x1f600\\xfb01\', ['X','_','1'], '\xa\\xa\\x9\_'))]).
seq(3881, [all(sub_string('\x130\\x3a3\\xe9\\x301\', 5, 0, 5, 1))]).
seq(3882, [downcase_atom('\x1c5\', abc)]).
seq(3883, [all(sub_atom(99999999999999999999, B, L, A, a))]).
seq(3884, [all(text_concat(X, "abc", '\x2028\\xa0\\x2028\'))]).
seq(3885, [all(char_type('\x212a\', upper))]).
seq(3886, [downcase_atom("a,b,,c", a)]).
seq(3887, [all(string_concat("", [98,32], [1,a]))]).
seq(3888, [split_string("", _, "\s\t\n", L)]).
seq(3889, [string_lower(['0','x','1','A'], abc)]).
seq(3890, [format_atom_('~@', [[104,105],1r3,'\x4e2d\'], A)]).
seq(3891, [all(char_type('\x2000\', csym))]).
seq(3892, [split_string('aA_', "", ".\x1c5\", L)]).
seq(3893, [all(code_type(178, digit(16)))]).
seq(3894, [string_lower('hello world', _)]).
seq(3895, [all(text_concat(X, 'f(X, "y")', [1114112]))]).
seq(3896, [split_string('\'\x9\A', "/", "\s\t\n", L)]).
seq(3897, [atom_codes(123, L)]).
seq(3898, [all(string_concat(X, Y, 1.5))]).
seq(3899, [all(sub_atom([8544,97,233,32,769], 0, 100, 3, _))]).
seq(3900, [all(char_type('\x200c\', prolog_identifier_continue))]).
seq(3901, [name(1.5, L)]).
seq(3902, [atom_number('12', N)]).
seq(3903, [atomic_list_concat(L, '', "\x9\")]).
seq(3904, [split_string('', "1\xa\", "\xc9\\x212a\", L)]).
seq(3905, [split_string([32,95,95], "ab", "ab", L)]).
seq(3906, [all(code_type(133, upper(L)))]).
seq(3907, [all(char_type('\x7098\', end_of_line))]).
seq(3908, [all(sub_string('\x0\.', -1, 5, _, 'X_1'))]).
seq(3909, [compare(O, '/path/to/x.pl', [223,769,92,304,97])]).
seq(3910, [collation_key([97,98,99], K)]).
seq(3911, [all(code_type(12353, ascii))]).
seq(3912, [format_atom_('~s', [], A)]).
seq(3913, [collation_key("a,b,,c", K)]).
seq(3914, [all(atom_concat("+_.-", ".\x2160\\x212a\b", Z))]).
seq(3915, [all(sub_atom('_  ', 2, 3, 5, _))]).
seq(3916, [collation_key('  pad  ', K)]).
seq(3917, [char_code(C, _)]).
seq(3918, [format_atom_('~+~w~+', [], A)]).
seq(3919, [atomics_to_string([[9,160,65313,769], [48,120,49,65]], S)]).
seq(3920, [text_to_string("\x130\a", S)]).
seq(3921, [all(sub_string("\xa0\'\xff21\", 0, 0, 5, 1))]).
seq(3922, [split_string('A0\xb5\0', "", "\s\t\n", L)]).
seq(3923, [upcase_atom('1', a)]).
seq(3924, [format_atom_('~50f', [], A)]).
seq(3925, [split_string('X_1', "", "\s\t\n", L)]).
seq(3926, [all(sub_atom(['\x2028\','\x17f\','\xe9\'], 3, 100, 2, _))]).
seq(3927, [all(sub_string("\xa\\x2160\", _, _, 0, _))]).
seq(3928, [atomic_list_concat(L, '', 'ab.')]).
seq(3929, [split_string([1,a], " ", "", L)]).
seq(3930, [atomic_list_concat(["."], R)]).
seq(3931, [format_atom_('~c', [], A)]).
seq(3932, [split_string('_ab.', "/", "ab", L)]).
seq(3933, [all(char_type('\xd7ff\', quote))]).
seq(3934, [all(code_type(131072, digit(10)))]).
seq(3935, [format_atom_('~a', [[104,105],write(z),3.5], A)]).
seq(3936, [all(code_type(-1, prolog_var_start))]).
seq(3937, [all(code_type(768, ascii))]).
seq(3938, [term_string(T, 'a. b')]).
seq(3939, [all(code_type(1024, digit(W,16)))]).
seq(3940, [all(sub_string('X_1', 2, 3, 100, "a.b.c"))]).
seq(3941, [format_atom_('~g', [1r3,-1234567], A)]).
seq(3942, [all(string_concat('a_.\\', Y, '\x130\\x660\- \x212a\\'\xfb01\'))]).
seq(3943, [all(char_type('\x200c\', digit(10)))]).
seq(3944, [all(sub_string(123, 2, 3, 100, "A\xa0\"))]).
seq(3945, [all(string_concat('/path/to/x.pl', -7, 'a\xa0\A'))]).
seq(3946, [all(char_type(44, alnum))]).
seq(3947, [all(char_type('0', ascii))]).
seq(3948, [atom_codes(123, L)]).
seq(3949, [atomic_list_concat(L, ' ', 1r3)]).
seq(3950, [split_string([], "", "\s\t\n", L)]).
seq(3951, [all(code_type(33, white))]).
seq(3952, [string_length('X_1', a)]).
seq(3953, [split_string("0.baa", " ", " ", L)]).
seq(3954, [atomic_list_concat([], -, R)]).
seq(3955, [all(code_type(1013, graph))]).
seq(3956, [atomic_list_concat([], R)]).
seq(3957, [all(char_type('z', ascii))]).
seq(3958, [all(code_type(181, upper))]).
seq(3959, [all(sub_string([97,97,97], B, L, A, ''))]).
seq(3960, [split_string('b\xa\.', ",", "ab", L)]).
seq(3961, [string_chars([46,95,931], L)]).
seq(3962, [split_string(-7, "", "\s\t\n", L)]).
seq(3963, [all(char_type('\x17fc8\', digit))]).
seq(3964, [format_atom_('~~~n', [[quoted(true)],3], A)]).
seq(3965, [all(sub_atom(f(a), 0, 5, 0, 1))]).
seq(3966, [all(sub_atom(" A\\_", 100, 1, 0, 'X_1'))]).
seq(3967, [upcase_atom('\'q\'', 3)]).
seq(3968, [all(sub_string([-1], 100, 5, _, _))]).
seq(3969, [all(char_type('[', prolog_symbol))]).
seq(3970, [split_string('abab', "/", " ", L)]).
seq(3971, [split_string('a.b.c', "ab", "", L)]).
seq(3972, [string_length('-12.5e3', 3)]).
seq(3973, [collation_key('', K)]).
seq(3974, [all(text_concat(".\\ \x9\", 1r3, "'_'\x130\\xc9\\xdf\"))]).
seq(3975, [format_atom_('~*c', [], A)]).
seq(3976, [atom_number('- 3', N)]).
seq(3977, [all(string_concat(X, Y, ""))]).
seq(3978, [all(sub_atom('', B, L, A, '0x1A'))]).
seq(3979, [compare(O, [97,90,769,48,43,65313,39], '')]).
seq(3980, [atomic_list_concat(L, '1', '')]).
seq(3981, [format_atom_('~+~w~+', [1r3,_,1r3], A)]).
seq(3982, [compare(O, ['a','_'], "_\\bA'")]).
seq(3983, [split_string(f(a), ".", "", L)]).
seq(3984, [atomic_list_concat(L, 1, [1114112])]).
seq(3985, [atom_length(['0','x','1','A'], a)]).
seq(3986, [format_atom_('~t~a~t~11+|', [1r3,"xy"], A)]).
seq(3987, [collation_key([1,a], K)]).
seq(3988, [split_string(T, "ab", "\s\t\n", L)]).
seq(3989, [all(code_type(131072, digit(16)))]).
seq(3990, [compare(O, [], '0x1A')]).
seq(3991, [split_string(1r3, " ", "\s\t\n", L)]).
seq(3992, [collation_key("a\xff21\ \x212a\\xdf\\xff21\\x1f600\", K)]).
seq(3993, [all(atom_concat(X, [39,97,32,65,9], 'abc'))]).
seq(3994, [all(char_type('\x2c6\', digit))]).
seq(3995, [all(code_type(128, graph))]).
seq(3996, [all(code_type(103707, print))]).
seq(3997, [all(string_concat('', Y, 'bb  A'))]).
seq(3998, [all(char_type(ab, graph))]).
seq(3999, [name([181,39,8490,32], L)]).
seq(4000, [format_atom_('~d', [], A)]).
