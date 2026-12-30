% Written by s13oddio_gen.py (seed 20261230); not edited by hand.
:- style_check(-singleton).
seq(4001, [all(code_type(43, csym))]).
seq(4002, [split_string("abc", "/", "\s\t\n", L)]).
seq(4003, [all(text_concat("_1 \xa\Z.1", "_'A._a\\", 'aaa'))]).
seq(4004, [term_to_atom(T, '[1,2|T]')]).
seq(4005, [atomic_list_concat([f(x)], R)]).
seq(4006, [split_string('a.b.c', "0x1A", "\s\t\n", L)]).
seq(4007, [all(code_type(65536, quote))]).
seq(4008, [term_to_atom(T, 'f(,)')]).
seq(4009, [compare(O, 1.0e10, "+-'")]).
seq(4010, [format_atom_('~p', ['\x4e2d\'], A)]).
seq(4011, [atom_codes('\xff21\0\xa0\\x2160\', L)]).
seq(4012, [all(string_concat([47,112,97,116,104,47,116,111,47,120,46,112,108], '0x1A', 1r3))]).
seq(4013, [atomic_list_concat(L, _, '\xa\\\\xa\_Z ')]).
seq(4014, [string_lower("a,b,,c", _)]).
seq(4015, [all(code_type(65533, to_lower(U)))]).
seq(4016, [all(atom_concat([], Y, "abc"))]).
seq(4017, [number_codes(N, "16'FF'")]).
seq(4018, [string("hello world")]).
seq(4019, [all(char_type('\x23ecd\', digit(16)))]).
seq(4020, [all(code_type('\x2460\', print))]).
seq(4021, [split_string("", "", " ", L)]).
seq(4022, [atomic_list_concat(L, '', 'abc')]).
seq(4023, [string_upper([-1], a)]).
seq(4024, [string_codes(S, 'abc')]).
seq(4025, [compare(O, '\x9\A0._', " 0Z\x17f\")]).
seq(4026, [all(sub_atom([97,48,32,48,32,95], _, 2, 2, _))]).
seq(4027, [atom_number('1e5', N)]).
seq(4028, [compare(O, '1\xa\A', f(a))]).
seq(4029, [all(text_concat('X_1', Y, 99999999999999999999))]).
seq(4030, [atomic_list_concat([a,_,_], -, R)]).
seq(4031, [all(sub_atom('_\x212a\', 2, -1, 1, _))]).
seq(4032, [compare(O, ' \xa\', '')]).
seq(4033, [compare(O, '.+-Z', '')]).
seq(4034, [all(sub_string(' \xe9\a\x2160\. ', 1, 0, 5, "  pad  "))]).
seq(4035, [atomic_list_concat([1,a,1,_], R)]).
seq(4036, [all(code_type(8260, print))]).
seq(4037, [atom_chars(99999999999999999999, L)]).
seq(4038, [string_length([98,98,92,39,48,65], 3)]).
seq(4039, [all(atom_concat(['h','e','l','l','o',' ','w','o','r','l','d'], [1,a], Z))]).
seq(4040, [all(sub_atom([], B, L, A, _))]).
seq(4041, [text_to_string('', S)]).
seq(4042, [format_atom_('~c', [[quoted(true)],write(z),write(z)], A)]).
seq(4043, [format_atom_('~+~w~+', [write(z),99999999999999999999], A)]).
seq(4044, [all(sub_atom('X_1', 2, 100, -1, a))]).
seq(4045, [term_string(f('$VAR'(3), "1b1_", - 1, -(1), [a|T]), A)]).
seq(4046, [term_to_atom(N, '.5')]).
seq(4047, [all(char_type('\xc481\', cntrl))]).
seq(4048, [split_string("\xa\\xa\\xff\\x1c5\\x0\", _, "\x2028\", L)]).
seq(4049, [format_atom_('~a~t~d~20|', [1], A)]).
seq(4050, [all(code_type(188, prolog_var_start))]).
seq(4051, [term_to_atom(N, '0.0e-400')]).
seq(4052, [all(atom_concat('.', Y, ""))]).
seq(4053, [char_code(C, 1114109)]).
seq(4054, [all(code_type('\x9\', newline))]).
seq(4055, [format_atom_('~~~n', [], A)]).
seq(4056, [all(char_type('\x20000\', prolog_var_start))]).
seq(4057, [all(atom_concat(X, Y, ['a','.','b','.','c']))]).
seq(4058, [term_string(T, '- (1)', [variable_names(V)])]).
seq(4059, [all(code_type(3664, code(K)))]).
seq(4060, [all(code_type(688, lower(U)))]).
seq(4061, [term_string(T, '[1,2|T]', [variable_names(V)])]).
seq(4062, [all(code_type(-1, code(K)))]).
seq(4063, [split_string('', "", "\s\t\n", L)]).
seq(4064, [term_string(T, 'f(X, Y, X)')]).
seq(4065, [all(sub_atom('-12.5e3', B, L, A, '1'))]).
seq(4066, [all(code_type(1114109, ascii))]).
seq(4067, [compare(O, '', '\x85\A\x212a\\x660\\x301\,')]).
seq(4068, [split_string("/path/to/x.pl", "", "", L)]).
seq(4069, [split_string('Z0b', _, "\s\t\n", L)]).
seq(4070, [all(sub_string('a,b,,c', B, L, A, 1))]).
seq(4071, [term_string(T, " A1_\x9\ ", [variable_names(V)])]).
seq(4072, [collation_key(1.0e10, K)]).
seq(4073, [format_atom_('~3c', [99999999999999999999,-1234567], A)]).
seq(4074, [all(atom_concat("", Y, '\x9\\x1f600\'))]).
seq(4075, [all(char_type('\xff3f\', lower))]).
seq(4076, [all(text_concat('a.b.c', 99999999999999999999, ['Z']))]).
seq(4077, [downcase_atom("", abc)]).
seq(4078, [atomic_list_concat([_,f(x),_,_], R)]).
seq(4079, [all(code_type(3651, upper))]).
seq(4080, [all(char_type('\x6523\', end_of_line))]).
seq(4081, [all(code_type(2406, ascii))]).
seq(4082, [format_atom_('~t~w~10||', [a,[104,105]], A)]).
seq(4083, [all(code_type(a, thousands_sep))]).
seq(4084, [atom_length('\xff21\\xdf\\x4e2d\\x3a3\', _)]).
seq(4085, [format_atom_('~0f', [3,[quoted(true)],write(z)], A)]).
seq(4086, [all(atom_concat(',\x0\\x212a\\x1f600\\x2028\\x17f\a', '\xc9\,', 99999999999999999999))]).
seq(4087, [text_to_string("+", S)]).
seq(4088, [compare(O, 'a,b,,c', '\'')]).
seq(4089, [atomic_list_concat([1], R)]).
seq(4090, [format_atom_('~+~w~+', [], A)]).
seq(4091, [split_string("a.b.c", "/", " ", L)]).
seq(4092, [format_atom_('~t~w~10||', [write(z)], A)]).
seq(4093, [all(char_type('\x21851\', newline))]).
seq(4094, [term_string(T, '"str" - 0''a', [variable_names(V)])]).
seq(4095, [term_string(T, 'a. b')]).
seq(4096, [split_string(-7, "a,b,,c", "", L)]).
seq(4097, [collation_key('a.b.c', K)]).
seq(4098, [all(sub_atom('_1\x9\', 1, 100, _, 1))]).
seq(4099, [atomic_list_concat(L, ',', "\x0\")]).
seq(4100, [atomic_list_concat(L, ' ', "\x3c2\")]).
seq(4101, [number_codes(N, "0o17")]).
seq(4102, [all(sub_string([10], 3, 1, 3, _))]).
seq(4103, [atom_to_term('- (1)', T, B)]).
seq(4104, [term_string(f('$VAR'(3), [32,32,112,97,100,32,32], - 1, -(1), [a|T]), A)]).
seq(4105, [all(char_type(a, csymf))]).
seq(4106, [split_string('\x9\\xa\a \'ZA', "/", "", L)]).
seq(4107, [compare(O, '\'', "")]).
seq(4108, [term_to_atom(f(X, 'A', '\'q\'', "b c", Y, X), A)]).
seq(4109, [all(char_type(ab, digit))]).
seq(4110, [string_chars('', L)]).
seq(4111, [all(sub_string("abc", B, L, A, _))]).
seq(4112, [atom_codes('_', L)]).
seq(4113, [atomic_list_concat([_,_], R)]).
seq(4114, [all(sub_string('\\', B, L, A, ' '))]).
seq(4115, [split_string('', "", "", L)]).
seq(4116, [atom_number(A, 1.5)]).
seq(4117, [all(sub_atom([a|_], 0, 2, 2, _))]).
seq(4118, [all(sub_atom('  pad  ', -1, 100, 2, '\xa\\x9\b'))]).
seq(4119, [all(text_concat("a_.bA", "0Za", '\\bA\x9\\' A'))]).
seq(4120, [atomic_list_concat([], 'hello world', R)]).
seq(4121, [term_to_atom(f(X, 'A', [], "b c", Y, X), A)]).
seq(4122, [atomic_list_concat([_,f(x),_,_], R)]).
seq(4123, [format_atom_('~c', [write(z),[quoted(true)],1], A)]).
seq(4124, [all(sub_string({}, B, L, A, 'a\\\x9\'))]).
seq(4125, [compare(O, 'a,b,,c', [1114112])]).
seq(4126, [term_string(T, 'Z ')]).
seq(4127, [term_string(f('$VAR'(3), [' ',' ','p','a','d',' ',' '], - 1, -(1), [a|T]), A)]).
seq(4128, [all(char_type('\x1d538\', digit(16)))]).
seq(4129, [string_length("\\A", _)]).
seq(4130, [collation_key('  pad  ', K)]).
seq(4131, [all(text_concat("", 99999999999999999999, ""))]).
seq(4132, [format_atom_('~d', [[quoted(true)],3], A)]).
seq(4133, [upcase_atom("\x9\\\1..'_", _)]).
seq(4134, [number_codes(1r3, L)]).
seq(4135, [format_atom_('~d', [], A)]).
seq(4136, [all(char_type('\x1680\', alpha))]).
seq(4137, [all(sub_atom(' a.', 2, 0, 100, "\x1c5\\x1f600\"))]).
seq(4138, [number_codes(1r3, L)]).
seq(4139, [all(sub_atom('-12.5e3', B, L, A, '\'q\''))]).
seq(4140, [all(char_type('\x398\', paren(C)))]).
seq(4141, [collation_key(123, K)]).
seq(4142, [all(string_concat(X, [97,44,98,44,44,99], "hello world"))]).
seq(4143, [all(char_type('\xff\', graph))]).
seq(4144, [char_code(C, 8560)]).
seq(4145, [upcase_atom("\x301\1-\x301\\x17f\'\x3a3\", abc)]).
seq(4146, [format_atom_('~2d', ['\x4e2d\'], A)]).
seq(4147, [atomic_list_concat([_,1], -, R)]).
seq(4148, [all(atom_concat(X, Y, []))]).
seq(4149, [split_string('[]', _, "", L)]).
seq(4150, [string_lower([1,a], _)]).
seq(4151, [all(string_concat("f(X, \"y\")", "", '-12.5e3'))]).
seq(4152, [format_atom_('~z', [], A)]).
seq(4153, [all(code_type(48, white))]).
seq(4154, [all(text_concat(X, [8544,8544,64257,201,9], [1114112]))]).
seq(4155, [atom_number(A, 1.5)]).
seq(4156, [term_to_atom(f(X, 'A', [a|_], "b c", Y, X), A)]).
seq(4157, [all(text_concat("a'_\\ Z'", '[]', Z))]).
seq(4158, [all(sub_atom('', _, 100, -1, 'b'))]).
seq(4159, [atomic_list_concat(L, 'X_1', " ")]).
seq(4160, [collation_key({}, K)]).
seq(4161, [all(sub_string("", 0, 5, 1, "hello world"))]).
seq(4162, [all(code_type(70929, cntrl))]).
seq(4163, [term_string(T, "-12.5e3", [variable_names(V)])]).
seq(4164, [atomic_list_concat(L, _, "")]).
seq(4165, [all(char_type('\x28a58\', end_of_line))]).
seq(4166, [all(code_type(65533, xdigit(W)))]).
seq(4167, [atomic_list_concat([_,a], '0', R)]).
seq(4168, [all(char_type('\x223c9\', digit(W,16)))]).
seq(4169, [all(code_type(15520, digit(16)))]).
seq(4170, [term_to_atom(N, '12')]).
seq(4171, [all(code_type(41826, digit(W,16)))]).
seq(4172, [term_string(T, 'a + b * c', [variable_names(V)])]).
seq(4173, [all(sub_string([98,48,48,32,98,95,46], 5, 1, 3, 1))]).
seq(4174, [compare(O, [90,181,32,44,181,48,769], [-1])]).
seq(4175, [format_atom_('~a~t~d~20|', [-1234567], A)]).
seq(4176, [atom_number(A, -0.0)]).
seq(4177, [format_atom_('~a~t~d~20|', [], A)]).
seq(4178, [compare(O, '', '\'')]).
seq(4179, [term_string(T, 'a + b * c')]).
seq(4180, [all(sub_atom(['\x3a3\',' ','\x0\'], 2, 1, 5, ''))]).
seq(4181, [number_string(N, "1 000")]).
seq(4182, [all(char_type('\x1d682\', quote))]).
seq(4183, [all(sub_atom([1,a], 0, _, _, a))]).
seq(4184, [atomic_list_concat(L, ab, "A,\xb5\\x130\.\x2028\")]).
seq(4185, [term_to_atom(N, '1e5')]).
seq(4186, [compare(O, 'abc', '\x9\AZb\x9\')]).
seq(4187, [term_to_atom(N, '0x1F')]).
seq(4188, [all(char_type('\x203f\', digit(10)))]).
seq(4189, [all(sub_atom('ZaAb0_b', B, L, A, _))]).
seq(4190, [collation_key("\\\x85\\x2160\ ", K)]).
seq(4191, [term_to_atom(T, 'a + b * c')]).
seq(4192, [all(text_concat(X, 'a,b,,c', "\xa\.\xa\ _"))]).
seq(4193, [atomic_list_concat([f(x),1,_,1], R)]).
seq(4194, [all(code_type(305, alnum))]).
seq(4195, [all(char_type('A', digit(16)))]).
seq(4196, [collation_key('aaa', K)]).
seq(4197, [all(atom_concat([97,44,98,44,44,99], Y, '\x0\b\xff\\x0\\x1f600\ '))]).
seq(4198, [all(code_type(920, digit))]).
seq(4199, [all(code_type(32, xdigit(W)))]).
seq(4200, [format_atom_('~c', [1r3,"xy",99999999999999999999], A)]).
seq(4201, [all(char_type('\xba\', prolog_identifier_continue))]).
seq(4202, [atom_number(A, -0.0)]).
seq(4203, [all(code_type(8544, upper(L)))]).
seq(4204, [term_to_atom(T, "\xa\1.Za")]).
seq(4205, [atom_number(A, 12)]).
seq(4206, [split_string("\x85\\x85\\xa0\\xa0\", "ab", "\s\t\n", L)]).
seq(4207, [atom_chars([-1], L)]).
seq(4208, [collation_key(1r3, K)]).
seq(4209, [split_string("+\xff\\xb5\-Z1", "/", "ab", L)]).
seq(4210, [all(string_concat('\xa\.\x9\', [49,90,32,48,95], Z))]).
seq(4211, [all(sub_string('1 ', 5, _, 5, "0"))]).
seq(4212, [string_lower([32,46,46,32,32], _)]).
seq(4213, [split_string(['/','p','a','t','h','/','t','o','/','x','.','p','l'], " ", "\x4e2d\b", L)]).
seq(4214, [atomic_list_concat(L, '', '1\x85\\x0\\x9\\xe9\\xff\')]).
seq(4215, [all(string_concat(X, "\xa\ a", [65,92,65]))]).
seq(4216, [all(text_concat(' _+_\x0\', Y, 'X_1'))]).
seq(4217, [all(char_type('\x27087\', lower))]).
seq(4218, [collation_key('0x1A', K)]).
seq(4219, [collation_key('.', K)]).
seq(4220, [all(char_type('\xa7\', newline))]).
seq(4221, [all(sub_atom(['.','\'',' ','_','\x9\','\xa\','\\'], _, 5, 1, a))]).
seq(4222, [upcase_atom('', a)]).
seq(4223, [all(char_type('\x9\', lower))]).
seq(4224, [atomic_list_concat([], R)]).
seq(4225, [number_codes(a, L)]).
seq(4226, [atom_chars('ZZ.b\'\\', L)]).
seq(4227, [name(N, "a.b.c")]).
seq(4228, [all(code_type(-1, decimal_point))]).
seq(4229, [all(sub_atom('a,b,,c', -1, _, 2, '_1'))]).
seq(4230, [format_atom_('~0f', ['A b'], A)]).
seq(4231, [compare(O, "a\x4e2d\ _ \\", ['a',',','b',',',',','c'])]).
seq(4232, [number_codes(1.0e-10, L)]).
seq(4233, [compare(O, {}, [931,32,20013,0,45,46])]).
seq(4234, [term_to_atom(T, '[1,2|T]')]).
seq(4235, [all(code_type(178, csym))]).
seq(4236, [split_string(99999999999999999999, "", "\s\t\n", L)]).
seq(4237, [atomic_list_concat(L, '', 1.5)]).
seq(4238, [all(sub_string(f(a), B, L, A, "abab"))]).
seq(4239, [format_atom_('~f', [[quoted(true)]], A)]).
seq(4240, [compare(O, '', 'a\xa\ ')]).
seq(4241, [split_string([95,10,97], " ", "\s\t\n", L)]).
seq(4242, [atomic_list_concat(L, 1, [453,8232,304,97,962,128512,931])]).
seq(4243, [atomic_list_concat(L, ',', "b0")]).
seq(4244, [term_string(T, '"str" - 0''a')]).
seq(4245, [all(code_type(13, prolog_var_start))]).
seq(4246, [compare(O, [-1], ['\xa0\','\x0\'])]).
seq(4247, [all(code_type(95, xdigit(W)))]).
seq(4248, [split_string("..\\ \x9\_", "/", "", L)]).
seq(4249, [all(code_type(8560, alpha))]).
seq(4250, [number_string(N, "-  3")]).
seq(4251, [all(sub_atom({}, _, 3, 100, 1))]).
seq(4252, [compare(O, "A\x9\  \x9\\\0", '1A\x9\Z .')]).
seq(4253, [all(sub_string('\x2028\\x4e2d\ \x660\\xfb01\\x2160\', 1, 0, 3, _))]).
seq(4254, [number_codes(N, "1_000")]).
seq(4255, [atomic_list_concat(L, ' ', ['a','.','b','.','c'])]).
seq(4256, [compare(O, 'a\x2028\\xa0\\x17f\A', 'abc')]).
seq(4257, [string_codes(S, [32,32,112,97,100,32,32])]).
seq(4258, [term_string(T, "X = 'A b'")]).
seq(4259, [format_atom_('~3c', [[quoted(true)],99999999999999999999,[104,105]], A)]).
seq(4260, [split_string('\xa\\xa\ _ \x9\a', "", "\s\t\n", L)]).
seq(4261, [all(char_type(122, upper(L)))]).
seq(4262, [atomic_list_concat([], -, R)]).
seq(4263, [atomic_list_concat(L, ',', "f(X, \"y\")")]).
seq(4264, [collation_key('hello world', K)]).
seq(4265, [atomic_list_concat(L, _, "")]).
seq(4266, [number_codes(99999999999999999999, L)]).
seq(4267, [atom_number('0\'a', N)]).
seq(4268, [all(atom_concat(X, [], '\''))]).
seq(4269, [collation_key(" Z ", K)]).
seq(4270, [all(sub_string('aaa', 0, _, 5, "\xa\"))]).
seq(4271, [format_atom_('~W', [], A)]).
seq(4272, [atom_number(A, 1.5)]).
seq(4273, [all(sub_atom(99999999999999999999, B, L, A, _))]).
seq(4274, [all(sub_string("hello world", 1, 3, 0, _))]).
seq(4275, [compare(O, 'a.b.c', '')]).
seq(4276, [term_string(f('$VAR'(3), '', - 1, -(1), [a|T]), A)]).
seq(4277, [term_to_atom(T, '/* c')]).
seq(4278, [format_atom_('~2d', ['A b',"xy",3], A)]).
seq(4279, [normalize_space(atom(A), '1\xff\\xff\')]).
seq(4280, [all(sub_string([a|_], B, L, A, _))]).
seq(4281, [downcase_atom('/path/to/x.pl', _)]).
seq(4282, [all(sub_atom('0x1A', 0, 2, 100, ""))]).
seq(4283, [all(text_concat(X, Y, ['_','a','a','a','\'']))]).
seq(4284, [term_to_atom(T, "\x2160\\xe9\0\x9\\xb5\")]).
seq(4285, [number_codes(1r3, L)]).
seq(4286, [atomic_list_concat(L, _, -7)]).
seq(4287, [term_string(T, '_G1+_')]).
seq(4288, [term_string(f('$VAR'(3), f(a), - 1, -(1), [a|T]), A)]).
seq(4289, [number_codes(N, "16'FF'")]).
seq(4290, [all(char_type('\x400\', csymf))]).
seq(4291, [atom_number('1r3', N)]).
seq(4292, [all(code_type(215, alnum))]).
seq(4293, [atom_number(A, 1.5)]).
seq(4294, [term_string(f('$VAR'(3), '\'q\'', - 1, -(1), [a|T]), A)]).
seq(4295, [format_atom_('~+~w~+', ['A b',1], A)]).
seq(4296, [all(string_concat('Zb\' ', Y, '+\x660\\x9\\xff21\A'))]).
seq(4297, [all(string_concat('\xe9\\xff21\\x2160\\x4e2d\ \xff21\', 123, Z))]).
seq(4298, [format_atom_('~w-~q', [], A)]).
seq(4299, [all(sub_atom('', B, L, A, ""))]).
seq(4300, [all(sub_atom([-1], 2, 1, -1, _))]).
seq(4301, [collation_key([90,65,48,98], K)]).
seq(4302, [all(string_concat('\xe9\\x2028\\x130\ \x1c5\\x9\\xe9\', '\xa\\xfb01\1Z', Z))]).
seq(4303, [all(sub_atom(['A',' ','b','.','0','0'], B, L, A, "_"))]).
seq(4304, [atom_to_term('[1,2|T]', T, B)]).
seq(4305, [string_codes(S, ',')]).
seq(4306, [atomic_list_concat([], -, R)]).
seq(4307, [all(atom_concat(X, Y, {}))]).
seq(4308, [all(code_type(171, xdigit(W)))]).
seq(4309, [atomic_list_concat([_,_], -, R)]).
seq(4310, [all(char_type('\x4e00\', digit(16)))]).
seq(4311, [format_atom_('~e', [], A)]).
seq(4312, [atomic_list_concat(L, ab, '0x1A')]).
seq(4313, [all(sub_string(-7, B, L, A, ' A\\'))]).
seq(4314, [all(code_type(55295, csymf))]).
seq(4315, [atomic_list_concat(L, 'hello world', ['b','\xa\','.'])]).
seq(4316, [atomic_list_concat([_,[32,43,8544,201,201,9,9],1], '.Z', R)]).
seq(4317, [format_atom_('~c', [3,1r3], A)]).
seq(4318, [all(code_type(8192, digit(W)))]).
seq(4319, [collation_key(123, K)]).
seq(4320, [all(sub_string(f(a), 5, 5, 2, 1))]).
seq(4321, [all(code_type(9, end_of_line))]).
seq(4322, [split_string(['a','b','c'], "ab", "\s\t\n", L)]).
seq(4323, [atom_codes('\'q\'', L)]).
seq(4324, [format_atom_('~50f', [1r3,3.5,_], A)]).
seq(4325, [split_string('0x1A', ".", " ", L)]).
seq(4326, [all(string_concat('\x660\\\\x9\-_\x9\', Y, '\' \xdf\\xdf\\x301\_\x1f600\'))]).
seq(4327, [atomic_list_concat(L, _, "a.b.c")]).
seq(4328, [all(sub_atom(T, B, L, A, _))]).
seq(4329, [term_string(f('$VAR'(3), "\xff21\a", - 1, -(1), [a|T]), A)]).
seq(4330, [string_codes(S, 123)]).
seq(4331, [split_string('', ",", "", L)]).
seq(4332, [atom_to_term("X = 'A b'", T, B)]).
seq(4333, [string_lower([32,160], abc)]).
seq(4334, [string_lower('\x9\A1 \xa\', abc)]).
seq(4335, [format_atom_('~?', [], A)]).
seq(4336, [all(atom_concat(X, 1r3, [65,97,10,32]))]).
seq(4337, [split_string('', _, "b", L)]).
seq(4338, [all(sub_string([97,97,97], B, L, A, a))]).
seq(4339, [atom_number(A, a)]).
seq(4340, [format_atom_('~e', ['A b',99999999999999999999], A)]).
seq(4341, [split_string("a,b,,c", ",", "ab", L)]).
seq(4342, [all(char_type('\xdf\', alnum))]).
seq(4343, [term_to_atom(f(X, 'A', '.', "b c", Y, X), A)]).
seq(4344, [term_to_atom(T, '"str" - 0''a')]).
seq(4345, [atomic_list_concat([], -, R)]).
seq(4346, [format_atom_('~t~w~10||', [], A)]).
seq(4347, [atomic_list_concat(L, ' ', 1r3)]).
seq(4348, [all(string_concat('a.b.c', '0.', "_.10Z "))]).
seq(4349, [all(atom_concat(X, [1114112], ''))]).
seq(4350, [split_string([], " ", "", L)]).
seq(4351, [string_chars('\'q\'', L)]).
seq(4352, [atomic_list_concat([], R)]).
seq(4353, [normalize_space(atom(A), 'b0\x9\.')]).
seq(4354, [term_to_atom(T, "X = 'A b'")]).
seq(4355, [atomic_list_concat(L, ' ', "f(X, \"y\")")]).
seq(4356, [all(string_concat([97,44,98,44,44,99], Y, Z))]).
seq(4357, [format_atom_('~3c', [[quoted(true)]], A)]).
seq(4358, [number_string(N, " 12")]).
seq(4359, [atom_number(A, _)]).
seq(4360, [all(sub_string("", 3, -1, 0, 1))]).
seq(4361, [atom_number(A, 1.5)]).
seq(4362, [split_string(123, "", "  pad  ", L)]).
seq(4363, [term_string(T, '"str" - 0''a')]).
seq(4364, [split_string(1.5, "ab", " ", L)]).
seq(4365, [split_string('/path/to/x.pl', "", "", L)]).
seq(4366, [all(sub_atom(',\xa0\\x1f600\A\x9\\xa\\x3c2\', B, L, A, a))]).
seq(4367, [atom_length([a|_], a)]).
seq(4368, [all(sub_string(" ", _, 100, 5, _))]).
seq(4369, [text_to_string("aaa", S)]).
seq(4370, [all(sub_string('\'q\'', 100, 1, 5, a))]).
seq(4371, [all(code_type(12445, csymf))]).
seq(4372, [all(sub_string('', 3, 0, 0, _))]).
seq(4373, [format_atom_('~2d', [99999999999999999999], A)]).
seq(4374, [split_string([8232], "/", "", L)]).
seq(4375, [all(sub_string("\x9\ A1._", 2, 100, 1, _))]).
seq(4376, [all(text_concat(X, Y, 1.0e10))]).
seq(4377, [atomics_to_string([1.5, 'a,b,,c'], S)]).
seq(4378, [all(string_concat(X, [90,32], 'a.b.c'))]).
seq(4379, [upcase_atom('.\\\x301\\x301\\\\xc9\\\', abc)]).
seq(4380, [all(code_type(188, period))]).
seq(4381, [all(sub_string('', 2, 5, 0, '\xc9\'))]).
seq(4382, [format_atom_('~d', [[quoted(true)],'A b'], A)]).
seq(4383, [all(code_type('|', decimal_point))]).
seq(4384, [atomic_list_concat(L, ".", -7)]).
seq(4385, [atom_number(A, 1.5)]).
seq(4386, [term_string(T, '{x,y}', [variable_names(V)])]).
seq(4387, [all(char_type(8203, space))]).
seq(4388, [atomic_list_concat([f(x),_,_,a], R)]).
seq(4389, [atom_number('0b102', N)]).
seq(4390, [all(sub_atom('f(X, "y")', B, L, A, ""))]).
seq(4391, [term_string(T, 'foo(')]).
seq(4392, [all(sub_atom("b\xff21\", B, L, A, ""))]).
seq(4393, [all(char_type(170, newline))]).
seq(4394, [string_lower("", abc)]).
seq(4395, [atomic_list_concat(L, ',', 1.5)]).
seq(4396, [all(code_type(42560, to_lower(U)))]).
seq(4397, [all(sub_atom('\x0\\x4e2d\', 2, _, 3, 1))]).
seq(4398, [format_atom_('~i~a', ['\x4e2d\',3.5], A)]).
seq(4399, [split_string('hello world', "", "", L)]).
seq(4400, [all(sub_atom('[]', _, 5, 2, a))]).
seq(4401, [all(text_concat([a|_], Y, 'abab'))]).
seq(4402, [compare(O, '\xa\', "\x2028\.Z-A\x130\")]).
seq(4403, [read_term_from_atom('\xa0\\x1f600\-\x9\', T, _)]).
seq(4404, [all(text_concat('a,b,,c', [39,32,95,46,90,65,32], '\xfb01\\xff21\,'))]).
seq(4405, [term_to_atom(f(X, 'A', 99999999999999999999, "b c", Y, X), A)]).
seq(4406, [normalize_space(atom(A), [9])]).
seq(4407, [atomic_list_concat(L, ',', 'b')]).
seq(4408, [atom_number(A, 12)]).
seq(4409, [number_codes(N, "3 foo")]).
seq(4410, [all(atom_concat(X, ['/','p','a','t','h','/','t','o','/','x','.','p','l'], ''))]).
seq(4411, [all(sub_atom('hello world', B, L, A, 1))]).
seq(4412, [all(code_type(124, decimal_point))]).
seq(4413, [all(char_type('\xb7\', alpha))]).
seq(4414, [all(char_type('\x10fffd\', newline))]).
seq(4415, [all(sub_string("", B, L, A, ''))]).
seq(4416, [number_string(N, "2r4")]).
seq(4417, [compare(O, _, '\x3a3\ \xc9\1')]).
seq(4418, [downcase_atom("\x1f600\", 3)]).
seq(4419, [atomic_list_concat(L, '', [])]).
seq(4420, [atom_to_term("  pad  ", T, B)]).
seq(4421, [char_code(C, _)]).
seq(4422, [atom_number('0o17', N)]).
seq(4423, [term_to_atom(N, '\x663\')]).
seq(4424, [term_string(T, "0x1A")]).
seq(4425, [all(sub_atom(['a','.','b','.','c'], 2, 0, 3, 'a,b,,c'))]).
seq(4426, [format_atom_('~W', [-1234567,3], A)]).
seq(4427, [atom_number('0o17', N)]).
seq(4428, [format_atom_('~t~2f~t~9||', [1,"xy",3.5], A)]).
seq(4429, [all(sub_string('', B, L, A, "b\x9\"))]).
seq(4430, [format_atom_('~p', [3.5,99999999999999999999,1], A)]).
seq(4431, [all(char_type('A', prolog_symbol))]).
seq(4432, [split_string('a\x9\\x17f\\x1f600\b\x2028\', "ab", "", L)]).
seq(4433, [compare(O, '0x1A', _)]).
seq(4434, [format_atom_('~e', [99999999999999999999,[104,105],3.5], A)]).
seq(4435, [atomic_list_concat([a,f(a),a,1], R)]).
seq(4436, [atomic_list_concat([f(x),_,"  A"], R)]).
seq(4437, [all(char_type('\xdf2\', prolog_var_start))]).
seq(4438, [all(char_type(ab, digit(10)))]).
seq(4439, [all(code_type(10, digit(16)))]).
seq(4440, [all(text_concat([45,32,43], "\x3c2\b\xe9\-\xa\\x212a\", Z))]).
seq(4441, [split_string('\'_b\'\x9\', "/", "", L)]).
seq(4442, [all(sub_string(1r3, B, L, A, "_\\"))]).
seq(4443, [all(sub_string([102,40,88,44,32,34,121,34,41], B, L, A, '\x85\\x85\'))]).
seq(4444, [all(code_type(38947, csym))]).
seq(4445, [all(char_type(ab, quote))]).
seq(4446, [all(code_type(31, newline))]).
seq(4447, [number_codes(1.0e-10, L)]).
seq(4448, [format_atom_('~0f', [[104,105]], A)]).
seq(4449, [all(sub_atom('abc', 0, 0, _, _))]).
seq(4450, [string_chars([a|_], L)]).
seq(4451, [all(atom_concat('\'q\'', [47,112,97,116,104,47,116,111,47,120,46,112,108], Z))]).
seq(4452, [compare(O, [102,40,88,44,32,34,121,34,41], '0x1A')]).
seq(4453, [atomic_list_concat(L, 1, -7)]).
seq(4454, [string_chars([a|_], L)]).
seq(4455, [atomic_list_concat(L, 1, '[]')]).
seq(4456, [split_string([1114112], "/", " ", L)]).
seq(4457, [all(atom_concat(X, [233,49,233,931], 'Aa1'))]).
seq(4458, [all(code_type(65901, xdigit(W)))]).
seq(4459, [all(sub_atom([45,44,65,95,931,92], 5, 0, 0, 1))]).
seq(4460, [all(code_type(0, space))]).
seq(4461, [format_atom_('~a~t~d~20|', [[104,105],1,[quoted(true)]], A)]).
seq(4462, [all(atom_concat("", 99999999999999999999, Z))]).
seq(4463, [all(char_type('\x300\', to_lower(U)))]).
seq(4464, [all(string_concat(1.5, "'\x2160\\x301\\xfb01\\x85\", [32,92]))]).
seq(4465, [string_upper([10], a)]).
seq(4466, [split_string("1 a", "ab", "", L)]).
seq(4467, [all(code_type('\xd\', punct))]).
seq(4468, [all(sub_string(1.5, 0, 1, 5, _))]).
seq(4469, [all(text_concat(1.0e10, '[]', 123))]).
seq(4470, [collation_key('[]', K)]).
seq(4471, [all(sub_atom('a,b,,c', B, L, A, ""))]).
seq(4472, [downcase_atom([95,10,65,97,10,39], _)]).
seq(4473, [all(code_type(1776, thousands_sep))]).
seq(4474, [all(char_type(ab, quote))]).
seq(4475, [atomic_list_concat(L, 1, ' 1  Z')]).
seq(4476, [all(atom_concat("", 99999999999999999999, ['/','p','a','t','h','/','t','o','/','x','.','p','l']))]).
seq(4477, [all(string_concat({}, Y, "\xff21\\x660\\x1c5\b\x9\\x17f\"))]).
seq(4478, [term_string(T, "X = 'A b'")]).
seq(4479, [atomic_list_concat(L, ab, '\x4e2d\\\\x212a\Z')]).
seq(4480, [number_codes(1r3, L)]).
seq(4481, [name(N, "")]).
seq(4482, [all(string_code(_, "", C))]).
seq(4483, [all(char_type('\x1680\', alnum))]).
seq(4484, [atomic_list_concat([], R)]).
seq(4485, [all(code_type(42560, end_of_line))]).
seq(4486, [split_string("X_1", " ", " ", L)]).
seq(4487, [all(string_concat('', Y, ['a','a','a']))]).
seq(4488, [collation_key([49,48,97,48,39,98], K)]).
seq(4489, [all(char_type('\x2180\', space))]).
seq(4490, [atomic_list_concat(L, '', [65])]).
seq(4491, [compare(O, 'a\\', 'Aaba')]).
seq(4492, [split_string('[]', " ", "-12.5e3", L)]).
seq(4493, [atomic_list_concat(L, _, "\x4e2d\")]).
seq(4494, [char_code(C, _)]).
seq(4495, [all(sub_atom(99999999999999999999, 0, 3, _, ''))]).
seq(4496, [atomic_list_concat([_,f(x)], -, R)]).
seq(4497, [split_string([160,8490,962,64257,304], "ab", " ", L)]).
seq(4498, [all(sub_string("f(X, \"y\")", 2, _, -1, _))]).
seq(4499, [downcase_atom("ZZ a  ", a)]).
seq(4500, [all(char_type('\x10400\', decimal_point))]).
seq(4501, [term_string(T, '\x130\')]).
seq(4502, [compare(O, "\x0\\x130\\xdf\\x85\\xb5\\xa\\x2160\", f(a))]).
seq(4503, [all(string_concat([], "\xa\b", Z))]).
seq(4504, [split_string('\x1c5\\x3c2\\x4e2d\_', "/", " ", L)]).
seq(4505, [all(char_type('\xa05c\', end_of_line))]).
seq(4506, [split_string(99999999999999999999, " ", "abab", L)]).
seq(4507, [all(char_type('\x1f130\', graph))]).
seq(4508, [all(code_type(178, graph))]).
seq(4509, [all(sub_string([a|_], _, 2, _, 'a.b.c'))]).
seq(4510, [collation_key(['\xa\','\x85\','\x3c2\','\xfb01\','\x17f\','\xff\'], K)]).
seq(4511, [number_codes(99999999999999999999, L)]).
seq(4512, [format_atom_('~f', [], A)]).
seq(4513, [atom_to_term("_aaAZZ", T, B)]).
seq(4514, [all(text_concat("a,b,,c", Y, []))]).
seq(4515, [format_atom_('~g', [], A)]).
seq(4516, [atomics_to_string(['\\ ', 'abc'], S)]).
seq(4517, [collation_key('aaa', K)]).
seq(4518, [downcase_atom({}, _)]).
seq(4519, [all(char_type(ab, digit(W,16)))]).
seq(4520, [normalize_space(atom(A), '[]')]).
seq(4521, [term_string(T, 'a. b', [variable_names(V)])]).
seq(4522, [atomic_list_concat(L, ' ', [65313,1632,769,39,10,64257,65])]).
seq(4523, [read_term_from_atom('0x1A', T, _)]).
seq(4524, [all(sub_string("\x1f600\\xdf\\xe9\,\x1c5\", -1, 1, 5, _))]).
seq(4525, [atom_length('.\xa\Ab\xa\0a', _)]).
seq(4526, [all(atom_concat('\\ \xa\00A0', '\xff\\xdf\\x2160\', '\xc9\A'))]).
seq(4527, [all(text_concat(X, '\\\\_\'\xa\Z', [97,97,97]))]).
seq(4528, [atomics_to_string([1r3, ''], S)]).
seq(4529, [all(code_type(192447, csymf))]).
seq(4530, [all(char_type('\xd\', white))]).
seq(4531, [all(code_type(-1, digit(16)))]).
seq(4532, [all(char_type(ab, csym))]).
seq(4533, [atom_length(1.5, _)]).
seq(4534, [all(code_type(40, lower(U)))]).
seq(4535, [all(string_concat("a.b.c", 'aaa', Z))]).
seq(4536, [format_atom_('~50f', [], A)]).
seq(4537, [format_atom_('~', [_,write(z),-1234567], A)]).
seq(4538, [all(sub_string("-12.5e3", B, L, A, a))]).
seq(4539, [all(sub_atom('\'q\'', B, L, A, 1))]).
seq(4540, [all(sub_atom('\x660\\x17f\', B, L, A, a))]).
seq(4541, [collation_key('.0\\ Z', K)]).
seq(4542, [term_string(f('$VAR'(3), 'a,b,,c', - 1, -(1), [a|T]), A)]).
seq(4543, [atomic_list_concat([_,a,_,'_aZ.ZZ\xa\'], R)]).
seq(4544, [all(string_concat(X, [20013,97,9,8490,46,9], '  pad  '))]).
seq(4545, [all(sub_atom(['a','b','c'], 100, 5, 5, _))]).
seq(4546, [split_string('abc', ",", " ", L)]).
seq(4547, [compare(O, "b\xc9\\xa\\x1f600\\x3c2\", f(a))]).
seq(4548, [all(sub_atom('\x4e2d\\'', 5, 1, 100, a))]).
seq(4549, [format_atom_('~e', [_,'\x4e2d\',_], A)]).
seq(4550, [atom_chars('abab', L)]).
seq(4551, [all(sub_string('\x660\\x130\\xb5\b', 2, 0, 3, _))]).
seq(4552, [split_string('b\'', "", " ", L)]).
seq(4553, [format_atom_('~t~w~10||', ['A b'], A)]).
seq(4554, [all(sub_string('1b', 100, 2, 0, ""))]).
seq(4555, [compare(O, ['0','x','1','A'], '\xfb01\Z\'\x4e2d\')]).
seq(4556, [all(string_concat("a.b.c", '', ''))]).
seq(4557, [normalize_space(atom(A), '\x3c2\0\xb5\\xff\')]).
seq(4558, [all(string_concat("_", "a\x9\\xc9\\x660\\x0\\x9\\xff21\", "\xa0\\x17f\'"))]).
seq(4559, [all(sub_atom([-1], B, L, A, _))]).
seq(4560, [term_string(f('$VAR'(3), 'abab', - 1, -(1), [a|T]), A)]).
seq(4561, [all(sub_string('_1A1 .', _, 1, 100, ""))]).
seq(4562, [all(sub_string("ab_' ", 5, 0, 3, _))]).
seq(4563, [term_to_atom(N, 'abc')]).
seq(4564, [term_string(T, 'f(X, Y, X)')]).
seq(4565, [char_code(C, 688)]).
seq(4566, [split_string(['a','a','a'], "/path/to/x.pl", "", L)]).
seq(4567, [collation_key('/path/to/x.pl', K)]).
seq(4568, [all(sub_string('a  \x9\\'Z', B, L, A, 1))]).
seq(4569, [all(sub_atom([95,10,39], B, L, A, 1))]).
seq(4570, [string_length('\x301\_\x0\\xff21\a', _)]).
seq(4571, [split_string('a.b.c', _, " ", L)]).
seq(4572, [atom_to_term('"str" - 0''a', T, B)]).
seq(4573, [format_atom_('~~~n', [], A)]).
seq(4574, [split_string('\\0', "/", "\s\t\n", L)]).
seq(4575, [compare(O, 'abc', [1114112])]).
seq(4576, [all(char_type(ab, xdigit(W)))]).
seq(4577, [format_atom_('~3e', [3], A)]).
seq(4578, [string_upper('[]', abc)]).
seq(4579, [all(sub_atom('A. \x9\Z\'_', B, L, A, _))]).
seq(4580, [all(char_type('\x2536e\', white))]).
seq(4581, [compare(O, '0x1A', ['a','Z',' '])]).
seq(4582, [atomic_list_concat(L, 1, "_'0\\")]).
seq(4583, [atomic_list_concat([a], '-12.5e3', R)]).
seq(4584, [number_codes(N, "abc")]).
seq(4585, [all(atom_concat(['\'','Z',' '], "", '\x9\a \x9\_.\x9\'))]).
seq(4586, [all(code_type(8239, prolog_atom_start))]).
seq(4587, [atomic_list_concat(L, 'A\x2160\', 1r3)]).
seq(4588, [all(code_type(186, xdigit(W)))]).
seq(4589, [normalize_space(atom(A), '')]).
seq(4590, [atom_number(A, a)]).
seq(4591, [all(code_type(1155, upper))]).
seq(4592, [term_to_atom(N, 'abc')]).
seq(4593, [atomic_list_concat([_,f(x),1.5], 'aaa', R)]).
seq(4594, [term_string(T, 'a + b * c')]).
seq(4595, [all(sub_string([104,101,108,108,111,32,119,111,114,108,100], 0, -1, 1, '\x17f\\x1c5\\xff21\'))]).
seq(4596, [term_string(f('$VAR'(3), '-12.5e3', - 1, -(1), [a|T]), A)]).
seq(4597, [string_chars('-12.5e3', L)]).
seq(4598, [atomic_list_concat([_,"\xff21\\x130\\xb5\a\xdf\_",f(x),1], '  pad  ', R)]).
seq(4599, [compare(O, 'X_1', [])]).
seq(4600, [compare(O, '', "\xa\. \xa\ 0")]).
seq(4601, [all(sub_atom('\'\\  _\\a', 5, 100, -1, _))]).
seq(4602, [number_string(N, "/**/3")]).
seq(4603, [all(char_type('\x398\', digit(W)))]).
seq(4604, [all(code_type(931, digit(16)))]).
seq(4605, [all(code_type(12445, digit(W)))]).
seq(4606, [all(char_type('\x2160\', period))]).
seq(4607, [all(sub_string("\xa\", B, L, A, 1))]).
seq(4608, [atomics_to_string(['1', [1114112]], S)]).
seq(4609, [all(sub_atom([931,46,65313,223,65313,0,65], B, L, A, "'q'"))]).
seq(4610, [all(string_code(3, ' _\\++\xff\', C))]).
seq(4611, [collation_key('abc', K)]).
seq(4612, [term_to_atom(f(X, 'A', "\\_", "b c", Y, X), A)]).
seq(4613, [number_string(N, "12.")]).
seq(4614, [compare(O, "", 99999999999999999999)]).
seq(4615, [term_string(f('$VAR'(3), "\x17f\-", - 1, -(1), [a|T]), A)]).
seq(4616, [atomic_list_concat([f(x),"Z\x130\\x17f\\x85\",1], R)]).
seq(4617, [all(sub_string('', B, L, A, "'"))]).
seq(4618, [atom_number('3 foo', N)]).
seq(4619, [all(code_type(96361, csymf))]).
seq(4620, [all(char_type('\x24c0a\', csymf))]).
seq(4621, [term_to_atom(N, ' 12')]).
seq(4622, [term_to_atom(f(X, 'A', 'a', "b c", Y, X), A)]).
seq(4623, [format_atom_('~50f', [], A)]).
seq(4624, [downcase_atom('f(X, "y")', _)]).
seq(4625, [format_atom_('~', ["xy",'A b'], A)]).
seq(4626, [atomic_list_concat([1], 'hello world', R)]).
seq(4627, [all(sub_string('\xa\0.\xa\', 1, 2, 3, _))]).
seq(4628, [format_atom_('~3c', [], A)]).
seq(4629, [string_upper("hello world", 3)]).
seq(4630, [all(sub_atom("abc", B, L, A, a))]).
seq(4631, [string_length('X_1', abc)]).
seq(4632, [all(char_type('[', paren(C)))]).
seq(4633, [format_atom_('~d', [], A)]).
seq(4634, [all(atom_concat('', 1.0e10, 1r3))]).
seq(4635, [compare(O, "1-", "")]).
seq(4636, [atomic_list_concat([a,1,f(x)], R)]).
seq(4637, [split_string([104,101,108,108,111,32,119,111,114,108,100], "", "ab", L)]).
seq(4638, [format_atom_('~D', [1r3], A)]).
seq(4639, [all(sub_atom(' 1\'_ aa', B, L, A, a))]).
seq(4640, [atomic_list_concat(L, ab, [a|_])]).
seq(4641, [char_code(C, a)]).
seq(4642, [split_string('hello world', _, "abab", L)]).
seq(4643, [format_atom_('~~~n', [1,write(z)], A)]).
seq(4644, [all(char_type('A', digit(W)))]).
seq(4645, [term_to_atom(N, '0\'a')]).
seq(4646, [term_to_atom(N, '\xff11\')]).
seq(4647, [atom_codes([20013,233], L)]).
seq(4648, [split_string('\x1c5\.\x9\\xb5\a\xff21\', "a.b.c", " ", L)]).
seq(4649, [all(sub_atom([], _, 5, 3, _))]).
seq(4650, [split_string("\x301\ \xa0\\x301\\xa\\xff21\", "X_1", "", L)]).
seq(4651, [number_codes(N, "")]).
seq(4652, [atomic_list_concat(["a.b.c",a,f(x)], R)]).
seq(4653, [collation_key([a|_], K)]).
seq(4654, [atomic_list_concat([-7,1], R)]).
seq(4655, [read_term_from_atom('-12.5e3', T, _)]).
seq(4656, [all(text_concat(X, '_AA0 a', '1\xb5\\x2160\\xff21\\xfb01\0'))]).
seq(4657, [split_string(1.5, "/", "", L)]).
seq(4658, [atomic_list_concat(L, ',', '\\ b_\xa\.\x9\')]).
seq(4659, [atom_to_term('f(,)', T, B)]).
seq(4660, [all(text_concat(X, Y, '\'\xa\Zb10_'))]).
seq(4661, [term_to_atom(N, '12.')]).
seq(4662, [format_atom_('~8r', [1r3], A)]).
seq(4663, [all(sub_atom('  pad  ', B, L, A, a))]).
seq(4664, [split_string('', ".", " ", L)]).
seq(4665, [all(sub_string([97,44,98,44,44,99], 0, 2, 5, a))]).
seq(4666, [atomic_list_concat(L, _, "")]).
seq(4667, [all(char_type('\x17f\', space))]).
seq(4668, [atomic_list_concat([a,f(x),_,a], '', R)]).
seq(4669, [normalize_space(atom(A), '')]).
seq(4670, [all(text_concat(-7, Y, ['0',' ',' ','\'','_','b','\'']))]).
seq(4671, [format_atom_('~a~t~d~20|', ["xy"], A)]).
seq(4672, [all(sub_string('\'\\\x9\\x9\', 0, 3, 5, a))]).
seq(4673, [split_string(-7, "", "", L)]).
seq(4674, [string_chars(['a','b','c'], L)]).
seq(4675, [split_string('\x1c5\\x17f\0\x2160\ ,\x1c5\', "", "", L)]).
seq(4676, [upcase_atom('abab', _)]).
seq(4677, [all(string_concat('-12.5e3', "X_1", ''))]).
seq(4678, [term_string(T, 'foo(', [variable_names(V)])]).
seq(4679, [name("\x9\'", L)]).
seq(4680, [term_to_atom(f(X, 'A', "\x2160\\x1c5\\xb5\\x2028\_", "b c", Y, X), A)]).
seq(4681, [all(sub_string([97,46,98,46,99], B, L, A, _))]).
seq(4682, [term_to_atom(f(X, 'A', '\'_a \x9\A\\', "b c", Y, X), A)]).
seq(4683, [atomic_list_concat([1,_,f(x),a], R)]).
seq(4684, [term_to_atom(f(X, 'A', "\x9\", "b c", Y, X), A)]).
seq(4685, [format_atom_('~50f', [write(z)], A)]).
seq(4686, [split_string(',.\xa\', "ab", "ab", L)]).
seq(4687, [number_codes(N, "-1.5NaN")]).
seq(4688, [all(sub_string('/path/to/x.pl', B, L, A, _))]).
seq(4689, [all(char_type(':', white))]).
seq(4690, [all(code_type(8260, digit))]).
seq(4691, [format_atom_('~e', [[quoted(true)],_], A)]).
seq(4692, [atom_to_term('{x,y}', T, B)]).
seq(4693, [all(char_type(':', space))]).
seq(4694, [name("A 'A", L)]).
seq(4695, [all(sub_atom("", 100, 1, 1, _))]).
seq(4696, [all(sub_string('a.b.c', B, L, A, "._"))]).
seq(4697, [collation_key("", K)]).
seq(4698, [collation_key("\xb5\Z\x660\ ", K)]).
seq(4699, [atomic_list_concat(L, 1, 'aaa')]).
seq(4700, [all(sub_string('Z0', B, L, A, a))]).
seq(4701, [all(sub_string('[]', 0, -1, 2, _))]).
seq(4702, [all(sub_string(1.5, 0, _, 100, _))]).
seq(4703, [all(code_type(8204, digit(10)))]).
seq(4704, [atomic_list_concat(L, ' ', 123)]).
seq(4705, [format_atom_('~g', [3,_], A)]).
seq(4706, [atomic_list_concat([_,_,'\'q\'',_], R)]).
seq(4707, [format_atom_('~g', [-1234567], A)]).
seq(4708, [all(atom_concat(X, '\'q\'', "_+"))]).
seq(4709, [split_string('f(X, "y")', " ", "abc", L)]).
seq(4710, [term_string(f('$VAR'(3), '\xa\\\Z10', - 1, -(1), [a|T]), A)]).
seq(4711, [all(string_concat(X, '', -7))]).
seq(4712, [atomic_list_concat(L, ".", [65])]).
seq(4713, [atom_to_term('f(,)', T, B)]).
seq(4714, [string_upper(1.5, 3)]).
seq(4715, [all(code_type(44, paren(C)))]).
seq(4716, [all(atom_concat('ZZ b', Y, 1r3))]).
seq(4717, [term_to_atom(T, "b00 b0")]).
seq(4718, [all(text_concat(X, ['a',',','b',',',',','c'], '  pad  '))]).
seq(4719, [all(char_type('\x180e\', lower(U)))]).
seq(4720, [all(code_type(42560, digit(16)))]).
seq(4721, [atom_number(A, 1.5)]).
seq(4722, [atom_number('1\x200b\', N)]).
seq(4723, [collation_key([32,32,32], K)]).
seq(4724, [format_atom_('~f', [3], A)]).
seq(4725, [name('0x1A', L)]).
seq(4726, [all(atom_concat('a.b.c', Y, 'a\xa\.\x2160\'))]).
seq(4727, [compare(O, '\x9\\'\x9\\xa\0', [-1])]).
seq(4728, [term_to_atom(T, 'f(X, Y, X)')]).
seq(4729, [all(char_type('\x130\', prolog_var_start))]).
seq(4730, [compare(O, '\'q\'', 'abab')]).
seq(4731, [format_atom_('~i~a', [_], A)]).
seq(4732, [collation_key([88,95,49], K)]).
seq(4733, [all(sub_string(1r3, B, L, A, "b"))]).
seq(4734, [number_codes(1r3, L)]).
seq(4735, [all(sub_string("hello world", B, L, A, 1))]).
seq(4736, [atomic_list_concat([], '_', R)]).
seq(4737, [split_string("\xa\\\0..1", _, " ", L)]).
seq(4738, [atom_to_term('foo(', T, B)]).
seq(4739, [all(sub_atom('', B, L, A, _))]).
seq(4740, [all(char_type('\x1c6\', decimal_point))]).
seq(4741, [all(string_concat(' \xb5\', Y, ''))]).
seq(4742, [all(atom_concat(X, Y, '0x1A'))]).
seq(4743, [all(string_concat('f(X, "y")', [95,32,46,32,95], '\xe9\\\'))]).
seq(4744, [split_string('', ".", "\s\t\n", L)]).
seq(4745, [all(char_type('\x7f\', punct))]).
seq(4746, [term_to_atom(N, '1e5')]).
seq(4747, [format_atom_('~', [], A)]).
seq(4748, [atom_number('1.8e308', N)]).
seq(4749, [collation_key(T, K)]).
seq(4750, [all(code_type(7838, period))]).
seq(4751, [number_string(N, "123456789012345678901234567890")]).
seq(4752, [atomic_list_concat([], R)]).
seq(4753, [split_string(99999999999999999999, "aaa", " ", L)]).
seq(4754, [string_length('0x1A', _)]).
seq(4755, [all(sub_atom('A \xe9\\xff21\+1', _, 2, -1, _))]).
seq(4756, [read_term_from_atom('', T, _)]).
seq(4757, [all(sub_atom('.b', B, L, A, 1))]).
seq(4758, [all(char_type('\xf7\', prolog_atom_start))]).
seq(4759, [split_string("'1", _, "\s\t\n", L)]).
seq(4760, [all(sub_string('\'', 5, 3, 1, a))]).
seq(4761, [compare(O, ".a\x4e2d\\x1f600\\x660\\x3a3\+", "")]).
seq(4762, [name("\x660\\xb5\\x660\a\x130\\x4e2d\_", L)]).
seq(4763, [atomic_list_concat([_,f(x)], R)]).
seq(4764, [all(atom_concat(X, [104,101,108,108,111,32,119,111,114,108,100], ''))]).
seq(4765, [all(sub_string("'q'", B, L, A, 'A  '))]).
seq(4766, [all(string_concat(1.5, "'.", Z))]).
seq(4767, [term_to_atom(f(X, 'A', ' 0b', "b c", Y, X), A)]).
seq(4768, [term_to_atom(N, '1.5e10')]).
seq(4769, [all(char_type('9', period))]).
seq(4770, [split_string(1r3, "", " ", L)]).
seq(4771, [collation_key('abc', K)]).
seq(4772, [split_string('b\'\\\x9\\xa\b1', ".", "\x0\", L)]).
seq(4774, [all(string_concat([], [], ''))]).
seq(4775, [all(string_concat('a0A\'A', 'X_1', Z))]).
seq(4776, [string_length("", abc)]).
seq(4777, [atomic_list_concat([a], R)]).
seq(4778, [string_lower("abab", 3)]).
seq(4779, [all(code_type(127, xdigit(W)))]).
seq(4780, [all(sub_atom('_\x9\', B, L, A, 1))]).
seq(4781, [all(char_type('\x2200\', digit(W,16)))]).
seq(4782, [all(code_type(124, decimal_point))]).
seq(4783, [all(sub_atom('', 3, _, -1, a))]).
seq(4784, [all(sub_atom("aaa", 5, 5, 5, 'a,b,,c'))]).
seq(4785, [split_string('0\x4e2d\\x4e2d\+\x130\\x212a\', _, "", L)]).
seq(4786, [collation_key(99999999999999999999, K)]).
seq(4787, [term_to_atom(T, 'a. b')]).
seq(4788, [string_codes(S, 'X_1')]).
seq(4789, [atom_to_term('{x,y}', T, B)]).
seq(4790, [all(text_concat(X, 'a.b.c', ""))]).
seq(4791, [atomic_list_concat([[-1],_], R)]).
seq(4792, [format_atom_('~0f', ["xy",-1234567], A)]).
seq(4793, [all(sub_atom('a,b,,c', B, L, A, _))]).
seq(4794, [all(atom_concat(X, 99999999999999999999, "0 Z \x9\1Z"))]).
seq(4795, [format_atom_('~w-~q', [write(z),write(z)], A)]).
seq(4796, [all(char_type('\x7f\', digit(10)))]).
seq(4797, [all(code_type(82393, lower))]).
seq(4798, [split_string('', ",", "\s\t\n", L)]).
seq(4799, [all(char_type('\xd7\', paren(C)))]).
seq(4800, [format_atom_('~t~2f~t~9||', [1], A)]).
seq(4801, [all(text_concat("", Y, "aaa"))]).
seq(4802, [string_lower("b\x212a\", a)]).
seq(4803, [atomic_list_concat([], R)]).
seq(4804, [all(sub_atom("\xfb01\_1\x4e2d\", 0, _, 1, _))]).
seq(4805, [term_string(f('$VAR'(3), '0x1A', - 1, -(1), [a|T]), A)]).
seq(4806, [split_string([-1], _, "", L)]).
seq(4807, [compare(O, '[]', "\xa\A")]).
seq(4808, [all(char_type('\x309d\', csymf))]).
seq(4809, [all(string_concat(X, '\x130\\'\x2160\\x2160\\x85\', '\'\'Z0.'))]).
seq(4810, [term_to_atom(T, '{x,y}')]).
seq(4811, [atom_number(A, 12)]).
seq(4812, [atom_to_term('[1,2|T]', T, B)]).
seq(4813, [term_string(T, 'Z_')]).
seq(4814, [format_atom_('~w-~q', [_], A)]).
seq(4815, [atomic_list_concat(L, 1, 'abab')]).
seq(4816, [number_codes(N, "0x1F")]).
seq(4817, [term_string(f('$VAR'(3), 'Zb11bA ', - 1, -(1), [a|T]), A)]).
seq(4818, [all(text_concat(X, Y, "a.b.c"))]).
seq(4819, [atomic_list_concat(L, '', -7)]).
seq(4820, [all(string_concat({}, [], Z))]).
seq(4821, [atomic_list_concat([f(x),123,f(x),_], -, R)]).
seq(4822, [format_atom_('~:d', ['A b',99999999999999999999,1r3], A)]).
seq(4823, [compare(O, " 1b_", ['X','_','1'])]).
seq(4824, [collation_key('', K)]).
seq(4825, [collation_key("Z\xa\0", K)]).
seq(4826, [collation_key('\x301\\\\x3a3\A\x212a\\x4e2d\\x0\', K)]).
seq(4827, [compare(O, 'a.b.c', '\xc9\')]).
seq(4828, [atomic_list_concat([f(a),_], R)]).
seq(4829, [split_string("X_1", ".", "", L)]).
seq(4830, [atomic_list_concat([1,1], '\xa0\\xc9\', R)]).
seq(4831, [atomic_list_concat(L, ',', 'a,b,,c')]).
seq(4832, [atom_number('0o17', N)]).
seq(4833, [all(char_type(':', quote))]).
seq(4834, [all(text_concat(X, '\xfb01\', [1,a]))]).
seq(4835, [format_atom_('~i~a', [1,99999999999999999999,[quoted(true)]], A)]).
seq(4836, [string_length('\x212a\\xe9\A\x1f600\1', abc)]).
seq(4837, [format_atom_('~3c', [], A)]).
seq(4838, [compare(O, [a|_], "aaa")]).
seq(4839, [all(code_type(55296, print))]).
seq(4840, [number_string(N, "abc")]).
seq(4841, [all(atom_concat('a.b.c', [], Z))]).
seq(4842, [all(code_type(6158, prolog_var_start))]).
seq(4843, [all(text_concat('\xdf\\x2160\\x85\A', "\x9\0.", ' '))]).
seq(4844, [collation_key([1114112], K)]).
seq(4845, [atom_number(A, 1.5)]).
seq(4846, [term_string(T, "X = 'A b'", [variable_names(V)])]).
seq(4847, [split_string([88,95,49], "ab", "ab", L)]).
seq(4848, [compare(O, ',', [65,233,46,223])]).
seq(4849, [all(sub_atom([88,95,49], 3, 3, 0, _))]).
seq(4850, [term_string(T, 'ZA\\ ', [variable_names(V)])]).
seq(4851, [all(char_type('\xa9\', punct))]).
seq(4852, [string_upper('__\xa0\\x130\', abc)]).
seq(4853, [all(code_type(5760, cntrl))]).
seq(4854, [collation_key(['\x3c2\'], K)]).
seq(4855, [text_to_string('\x9\\x9\\'_ \\', S)]).
seq(4856, [all(char_type('\x2000\', digit(10)))]).
seq(4857, [all(sub_atom('\x2160\0\x1f600\Z\xb5\Z\xff\', B, L, A, a))]).
seq(4858, [atomic_list_concat([f(x),_], ' a', R)]).
seq(4859, [term_string(f('$VAR'(3), '-12.5e3', - 1, -(1), [a|T]), A)]).
seq(4860, [format_atom_('~s', [], A)]).
seq(4861, [atom_to_term('- (1)', T, B)]).
seq(4862, [all(sub_atom('aaa', 1, -1, 5, '\xa\\\'))]).
seq(4863, [all(code_type(84190, xdigit(W)))]).
seq(4864, [collation_key("Z0", K)]).
seq(4865, [number_string(N, "123456789012345678901234567890")]).
seq(4866, [split_string(' \xa\\'', ".", "", L)]).
seq(4867, [atomic_list_concat([_,'b1\'a\x9\',a], R)]).
seq(4868, [collation_key(1.0e10, K)]).
seq(4869, [all(text_concat(X, '  pad  ', 'abab'))]).
seq(4870, [format_atom_('~g', [a], A)]).
seq(4871, [all(char_type('\x1e9e\', decimal_point))]).
seq(4872, [term_string(T, 'foo(')]).
seq(4873, [upcase_atom('', 3)]).
seq(4874, [char_code(C, a)]).
seq(4875, [format_atom_('~W', ['A b',1,'A b'], A)]).
seq(4876, [all(sub_atom('-12.5e3', 1, 3, 0, a))]).
seq(4877, [format_atom_('~2d', [1r3,"xy",'\x4e2d\'], A)]).
seq(4878, [all(code_type(3664, decimal_point))]).
seq(4879, [split_string(1r3, _, "", L)]).
seq(4880, [all(sub_string("\x9\", 100, _, 5, _))]).
seq(4881, [all(code_type(8704, lower(U)))]).
seq(4882, [format_atom_('~3c', [3.5,"xy"], A)]).
seq(4883, [format_atom_('~a', [3,1,-1234567], A)]).
seq(4884, [all(sub_string("", 5, -1, 2, _))]).
seq(4885, [atomic_list_concat([1,a,a], ' ', R)]).
seq(4886, [char_code(C, _)]).
seq(4887, [number_string(N, "\xff11\")]).
seq(4888, [split_string('  pad  ', " ", " ", L)]).
seq(4889, [all(sub_string('0x1A', B, L, A, _))]).
seq(4890, [all(char_type('\xf667\', lower))]).
seq(4891, [atomic_list_concat([f(x),f(x),a,a], '\x130\', R)]).
seq(4892, [number_codes(a, L)]).
seq(4893, [all(string_code(1, [1114112], C))]).
seq(4894, [all(text_concat(X, [-1], '\x85\\xdf\\x1f600\\x130\\xff\'))]).
seq(4895, [format_atom_('~:d', [_,a], A)]).
seq(4896, [format_atom_('~d', [], A)]).
seq(4897, [atomic_list_concat(L, ".", 1.5)]).
seq(4898, [compare(O, 'Z', [97])]).
seq(4899, [term_string(T, '"str" - 0''a')]).
seq(4900, [collation_key("  pad  ", K)]).
seq(4901, [all(string_concat("b_", "X_1", ".b\xff\\x3a3\ "))]).
seq(4902, [atom_to_term("X = 'A b'", T, B)]).
seq(4903, [all(atom_concat('f(X, "y")', '\xc9\\x301\\x3c2\\x3a3\1\x0\', Z))]).
seq(4904, [all(char_type('\x309d\', ascii))]).
seq(4905, [term_to_atom(T, '[1,2|T]')]).
seq(4906, [atomic_list_concat(L, ab, '/path/to/x.pl')]).
seq(4907, [all(sub_atom('\x1f600\.\x0\\x2160\\xa0\', B, L, A, _))]).
seq(4908, [all(code_type(98887, punct))]).
seq(4909, [atom_length(-7, 3)]).
seq(4910, [collation_key('hello world', K)]).
seq(4911, [atomic_list_concat(L, ',', 123)]).
seq(4912, [atomic_list_concat([a], R)]).
seq(4913, [atomic_list_concat([f(x),f(x),_], R)]).
seq(4914, [all(code_type(121527, to_lower(U)))]).
seq(4915, [upcase_atom('', _)]).
seq(4916, [all(sub_atom(123, 1, 0, 3, '\x301\'))]).
seq(4917, [string_lower([-1], _)]).
seq(4918, [all(char_type('\xbc\', digit(W)))]).
seq(4919, [all(char_type('\xb2\', print))]).
seq(4920, [term_string(f('$VAR'(3), [], - 1, -(1), [a|T]), A)]).
seq(4921, [all(sub_atom("", 1, 5, 5, "\\\xff21\"))]).
seq(4922, [atomic_list_concat(L, ab, "")]).
seq(4923, [all(sub_string('\xe9\\x301\', B, L, A, '-12.5e3'))]).
seq(4924, [format_atom_('~W', [a,a,_], A)]).
seq(4925, [term_string(T, '- (1)')]).
seq(4926, [all(char_type(101837, graph))]).
seq(4927, [all(text_concat(X, 99999999999999999999, ''))]).
seq(4928, [all(code_type('\x2028\', lower(U)))]).
seq(4929, [string('a')]).
seq(4930, [all(char_type('$', code(K)))]).
seq(4931, [compare(O, "", ['\xff\','\x4e2d\','\x301\','\xa\','\x301\'])]).
seq(4932, [read_term_from_atom('', T, _)]).
seq(4933, [all(code_type('\xdf\', upper(L)))]).
seq(4934, [string_length("b\\\xa\", _)]).
seq(4935, [term_to_atom(f(X, 'A', 1.0e10, "b c", Y, X), A)]).
seq(4936, [all(sub_atom(1r3, B, L, A, ""))]).
seq(4937, [all(sub_string([102,40,88,44,32,34,121,34,41], -1, 2, 0, a))]).
seq(4938, [compare(O, '0x1A', "/path/to/x.pl")]).
seq(4939, [all(sub_string('\x9\\\\x1f600\\\0\x3a3\.', B, L, A, a))]).
seq(4940, [atomic_list_concat([f(x),a], -, R)]).
seq(4941, [split_string('A\x3a3\\x17f\\x212a\0', "", "", L)]).
seq(4942, [number_codes(N, "0.0e-400")]).
seq(4943, [atomic_list_concat(L, '', [97,98,97,98])]).
seq(4944, [atomic_list_concat(L, '', T)]).
seq(4945, [all(char_type('\x10000\', digit(16)))]).
seq(4946, [all(sub_atom([-1], B, L, A, 1))]).
seq(4947, [all(sub_atom([1114112], -1, 3, 0, '\x9\ 1'))]).
seq(4948, [all(sub_atom('\x17f\\x0\', 3, 0, 1, 1))]).
seq(4949, [number_codes(N, "12.")]).
seq(4950, [split_string([39,97,98], ",", " ", L)]).
seq(4951, [all(sub_string(T, B, L, A, ''))]).
seq(4952, [split_string([128512,92], "\\\xa\ ", "", L)]).
seq(4953, [all(sub_atom([45,49,50,46,53,101,51], B, L, A, a))]).
seq(4954, [all(char_type(ab, end_of_line))]).
seq(4955, [all(sub_string('hello world', 2, 5, 2, a))]).
seq(4956, [normalize_space(atom(A), "0.aA")]).
seq(4957, [atom_to_term('{x,y}', T, B)]).
seq(4958, [compare(O, [a|_], '_ .a\'\xa\\\')]).
seq(4959, [format_atom_('~D', [write(z),'\x4e2d\'], A)]).
seq(4960, [all(sub_atom('[]', B, L, A, a))]).
seq(4961, [compare(O, "", ".bZa_")]).
seq(4962, [atom_number(A, 12)]).
seq(4963, [all(char_type('\x17f\', digit(10)))]).
seq(4964, [split_string("\xe9\\x9\\x1f600\\xff21\\x2028\\x130\\xe9\", "\xa\", "", L)]).
seq(4965, [atomic_list_concat(L, ".", [a|_])]).
seq(4966, [term_string(T, '"str" - 0''a')]).
seq(4967, [all(sub_atom([], 3, _, 1, a))]).
seq(4968, [term_to_atom(T, 'a. b')]).
seq(4969, [all(code_type(160, paren(C)))]).
seq(4970, [all(string_concat('a.b.c', Y, [90,49]))]).
seq(4971, [atom_chars('.1Z\\', L)]).
seq(4972, [all(char_type('\x18a2a\', thousands_sep))]).
seq(4973, [all(code_type(171498, prolog_symbol))]).
seq(4974, [format_atom_('~i~a', [[quoted(true)],[quoted(true)]], A)]).
seq(4975, [all(sub_string([a|_], -1, 1, 2, a))]).
seq(4976, [all(code_type(131072, newline))]).
seq(4977, [all(code_type(133, csymf))]).
seq(4978, [all(char_type('\x205f\', lower(U)))]).
seq(4979, [upcase_atom([95,453,962,10,46,383], _)]).
seq(4980, [all(code_type(175385, prolog_var_start))]).
seq(4981, [atom_codes(123, L)]).
seq(4982, [atom_number('36\'ZZ\'', N)]).
seq(4983, [upcase_atom("\x2028\\x3c2\\x212a\\x2160\1\xc9\", 3)]).
seq(4984, [atom_codes(".", L)]).
seq(4985, [all(sub_string([1,a], B, L, A, _))]).
seq(4986, [term_string(f('$VAR'(3), '\x660\', - 1, -(1), [a|T]), A)]).
seq(4987, [all(code_type(65343, upper(L)))]).
seq(4988, [all(sub_string('.\x1f600\\x1f600\\x9\\x17f\', 2, 3, 2, _))]).
seq(4989, [collation_key(1.5, K)]).
seq(4990, [all(sub_atom('a,b,,c', 2, 2, 3, 'a,b,,c'))]).
seq(4991, [all(sub_atom(['\'','q','\''], 5, -1, 1, _))]).
seq(4992, [all(sub_string([' ',' ','p','a','d',' ',' '], 0, 1, 1, '0x1A'))]).
seq(4993, [string_chars([], L)]).
seq(4994, [term_string(f('$VAR'(3), '\x3a3\\'', - 1, -(1), [a|T]), A)]).
seq(4995, [number_string(N, "3 foo")]).
seq(4996, [all(string_concat(X, "abc", "__'"))]).
seq(4997, [format_atom_('~*c', ['A b',1], A)]).
seq(4998, [split_string([97,98,97,98], "/", " ", L)]).
seq(4999, [split_string("", "/", "\s\t\n", L)]).
seq(5000, [all(code_type(8204, period))]).
