% Written by s13oddio_gen.py (seed 20261230); not edited by hand.
:- style_check(-singleton).
seq(5001, [split_string('a.b.c', " ", "", L)]).
seq(5002, [split_string('\\\x9\Ab1\'', ",", "", L)]).
seq(5003, [all(char_type('0', prolog_identifier_continue))]).
seq(5004, [all(char_type('\xfffd\', lower(U)))]).
seq(5005, [all(char_type(ab, prolog_var_start))]).
seq(5006, [all(sub_string('', 3, 5, 5, 1))]).
seq(5007, [format_atom_('~2d', [], A)]).
seq(5008, [atomic_list_concat([f(x),[-1],a,a], R)]).
seq(5009, [all(string_concat('abc', '\x1c5\+\xa0\ZA\xa\ ', Z))]).
seq(5010, [atomic_list_concat([], -, R)]).
seq(5011, [term_string(T, '- (1)', [variable_names(V)])]).
seq(5012, [term_to_atom(T, "1'\\A.b")]).
seq(5013, [collation_key('\x3a3\\x4e2d\', K)]).
seq(5014, [format_atom_('~z', [], A)]).
seq(5015, [all(sub_string("-_\xc9\'", 2, _, 5, '  pad  '))]).
seq(5016, [compare(O, "", ['a','a','a'])]).
seq(5017, [format_atom_('~@', [_], A)]).
seq(5018, [collation_key(123, K)]).
seq(5019, [atomic_list_concat([1,f(x)], 'abab', R)]).
seq(5020, [term_to_atom(T, 'a + b * c')]).
seq(5021, [all(sub_atom([97,98,97,98], _, 5, 0, a))]).
seq(5022, [term_to_atom(f(X, 'A', 1.0e10, "b c", Y, X), A)]).
seq(5023, [string_upper('', _)]).
seq(5024, [all(char_type(':', alpha))]).
seq(5025, [all(char_type('\x142a5\', white))]).
seq(5026, [number_string(N, "12.")]).
seq(5027, [atom_number('-12', N)]).
seq(5028, [collation_key('/path/to/x.pl', K)]).
seq(5029, [split_string("b", ".", " ", L)]).
seq(5030, [atomic_list_concat(L, 1, 1.5)]).
seq(5031, [all(text_concat(X, Y, 'X_1'))]).
seq(5032, [all(atom_concat(['\x17f\','\x301\','\xff\','\x0\','b','\x2160\'], Y, ''))]).
seq(5033, [format_atom_('~8r', ["xy",[quoted(true)]], A)]).
seq(5034, [split_string('  pad  ', ",", " ", L)]).
seq(5035, [term_to_atom(f(X, 'A', [39,92,49,9,39,97,32], "b c", Y, X), A)]).
seq(5036, [all(sub_string(" \x212a\\x2028\\xa0\", -1, 3, 2, 1))]).
seq(5037, [split_string([a|_], "ab", " ", L)]).
seq(5038, [all(char_type(ab, punct))]).
seq(5039, [atomic_list_concat([a,1], '\x85\', R)]).
seq(5040, [downcase_atom("abab", 3)]).
seq(5041, [all(sub_string('bZ.', B, L, A, 1))]).
seq(5042, [all(sub_string(['-','\x660\'], B, L, A, _))]).
seq(5043, [all(string_concat(X, 'aaa', '/path/to/x.pl'))]).
seq(5044, [atomic_list_concat(L, 1, 'a..  ')]).
seq(5045, [all(atom_concat("a\x9\\\\\a", Y, "\\\x9\\xb5\"))]).
seq(5046, [all(char_type('\x398\', prolog_identifier_continue))]).
seq(5047, [term_to_atom(N, '0.0e-400')]).
seq(5048, [upcase_atom([97,44,98,44,44,99], a)]).
seq(5049, [all(code_type(-1, prolog_var_start))]).
seq(5050, [all(sub_atom(' Z\x9\', 3, _, 100, _))]).
seq(5051, [all(string_concat(X, Y, [90,39,49]))]).
seq(5052, [downcase_atom('a.b.c', _)]).
seq(5053, [format_atom_('~a~t~d~20|', [[quoted(true)]], A)]).
seq(5054, [all(code_type('\x2102\', quote))]).
seq(5055, [all(text_concat(X, Y, "\x3c2\\x2028\\xb5\"))]).
seq(5056, [format_atom_('~r', [_,a], A)]).
seq(5057, [atomic_list_concat(L, _, ['\''])]).
seq(5058, [atomic_list_concat(['\x212a\\x212a\.A\x301\\x660\\xfb01\','\xa\\x3a3\+\xe9\',f(x),"f(X, \"y\")"], '\'', R)]).
seq(5059, [split_string(1.5, "X_1", "\s\t\n", L)]).
seq(5060, [format_atom_('~8r', ['A b',[quoted(true)],1r3], A)]).
seq(5061, [format_atom_('~a', [1r3], A)]).
seq(5062, [compare(O, [1114112], 'a1 b\\1')]).
seq(5063, [all(char_type(9398, period))]).
seq(5064, [atomic_list_concat([f(x),f(x),f(x)], R)]).
seq(5065, [all(atom_concat("abab", 'a,b,,c', Z))]).
seq(5066, [compare(O, '', '\x130\\x0\')]).
seq(5067, [format_atom_('~a', [], A)]).
seq(5068, [atomic_list_concat([a], -, R)]).
seq(5069, [split_string([201,8544], "ab", "ab", L)]).
seq(5070, [atomics_to_string(['\xdf\\xa0\', _], S)]).
seq(5071, [all(atom_concat('abc', -7, 'abab'))]).
seq(5072, [format_atom_('~t~a~t~11+|', [_], A)]).
seq(5073, [all(sub_string('--,\xc9\', 0, 0, _, 1))]).
seq(5074, [string_upper("abab", 3)]).
seq(5075, [compare(O, "\x2160\\xe9\\xfb01\ \xa\", 'a.b.c')]).
seq(5076, [all(sub_atom(1.5, B, L, A, _))]).
seq(5077, [all(char_type('\x20eac\', digit(W)))]).
seq(5078, [string_codes(S, "\x0\0")]).
seq(5079, [all(char_type('\x483\', digit))]).
seq(5080, [split_string(1.5, "/", "", L)]).
seq(5081, [split_string('\xdf\', ".", "A", L)]).
seq(5082, [term_to_atom(f(X, 'A', "'aZ", "b c", Y, X), A)]).
seq(5083, [atomic_list_concat(L, _, {})]).
seq(5084, [atomic_list_concat([f(x)], R)]).
seq(5085, [all(sub_atom(123, B, L, A, a))]).
seq(5086, [all(code_type(113362, prolog_identifier_continue))]).
seq(5087, [all(code_type(12353, digit))]).
seq(5088, [number_codes(12, L)]).
seq(5089, [term_to_atom(N, '12')]).
seq(5090, [collation_key('[]', K)]).
seq(5091, [all(code_type(44576, quote))]).
seq(5092, [format_atom_('~16R', [_,'\x4e2d\',_], A)]).
seq(5093, [atom_number('1.0Inf', N)]).
seq(5094, [all(atom_concat([92,48,10,97,98,92,48], Y, '\x4e2d\\x130\\x17f\\xb5\1'))]).
seq(5095, [term_string(T, 'a + b * c')]).
seq(5096, [all(sub_string('\\Za\'', -1, 5, 2, ''))]).
seq(5097, [term_string(T, 'a + b * c')]).
seq(5098, [collation_key(f(a), K)]).
seq(5099, [all(atom_concat('', '', Z))]).
seq(5100, [term_to_atom(f(X, 'A', '.\xa\0  \\', "b c", Y, X), A)]).
seq(5101, [text_to_string('A\x3a3\\xa\\x301\\x2160\\x2028\', S)]).
seq(5102, [split_string(T, ".", " ", L)]).
seq(5103, [string_upper('', 3)]).
seq(5104, [all(sub_atom(' ab', 2, 1, _, ''))]).
seq(5105, [atomic_list_concat(L, 1, "")]).
seq(5106, [atomic_list_concat([], '-12.5e3', R)]).
seq(5107, [all(string_concat(['\xa\','.','\'','.','_'], [-1], Z))]).
seq(5108, [atom_length({}, abc)]).
seq(5109, [all(char_type('\x3c2\', upper(L)))]).
seq(5110, [number_codes(N, "%c\xa\3")]).
seq(5111, [number_codes(1.0e-10, L)]).
seq(5112, [all(char_type('\x2200\', lower))]).
seq(5113, [downcase_atom('\xa0\\x3a3\\x2028\\x212a\1\xc9\', abc)]).
seq(5114, [all(sub_atom([a|_], 100, 0, 2, a))]).
seq(5115, [compare(O, '1ZA0 \xa\', ' \xa\ a.Ab')]).
seq(5116, [format_atom_('~t~w~10||', [], A)]).
seq(5117, [atom_codes("", L)]).
seq(5118, [collation_key([' ',' ','p','a','d',' ',' '], K)]).
seq(5119, [all(sub_atom("", B, L, A, 'f(X, "y")'))]).
seq(5120, [all(char_type('\xe0\', graph))]).
seq(5121, [all(sub_string([201,49,49,233,0,32,8232], 2, 1, 5, ''))]).
seq(5122, [split_string(1.5, ".", "abc", L)]).
seq(5123, [atomic_list_concat([f(x),1,1], R)]).
seq(5124, [string_lower(['A','\xa\','\x301\','\xb5\','b','\xff\','.'], abc)]).
seq(5125, [all(sub_string(f(a), 100, 1, 5, _))]).
seq(5126, [term_string(T, '/* c', [variable_names(V)])]).
seq(5127, [all(code_type(50611, quote))]).
seq(5128, [all(sub_string(T, B, L, A, _))]).
seq(5129, [format_atom_('~+~w~+', [], A)]).
seq(5130, [compare(O, {}, "X_1")]).
seq(5131, [all(sub_atom("", B, L, A, 1))]).
seq(5132, [atom_number('%c\xa\3', N)]).
seq(5133, [upcase_atom('a,b,,c', _)]).
seq(5134, [compare(O, "", ".b_")]).
seq(5135, [all(code_type(120120, csym))]).
seq(5136, [char_code(C, _)]).
seq(5137, [atom_length("\x9\1  0\x9\A", _)]).
seq(5138, [all(char_type('\x203f\', period))]).
seq(5139, [split_string("Z0\\", "-12.5e3", " ", L)]).
seq(5140, [atom_number(A, 1.5)]).
seq(5141, [compare(O, '\x3a3\\xfb01\-0 \x1f600\\x2160\', '\x1c5\.\'\x1f600\\x17f\\x17f\')]).
seq(5142, [all(char_type(ab, alnum))]).
seq(5143, [term_string(f('$VAR'(3), '', - 1, -(1), [a|T]), A)]).
seq(5144, [string_length('[]', abc)]).
seq(5145, [atom_number(A, a)]).
seq(5146, [term_string(f('$VAR'(3), '\xa\\x9\\'b1\\', - 1, -(1), [a|T]), A)]).
seq(5147, [all(sub_string(' \x9\AZ', -1, 2, 1, _))]).
seq(5148, [format_atom_('~z', [1,_,3.5], A)]).
seq(5149, [all(code_type(109015, space))]).
seq(5150, [compare(O, '-12.5e3', '')]).
seq(5151, [split_string('X_1', "/", "ab", L)]).
seq(5152, [atomic_list_concat([f(x),f(x)], '-12.5e3', R)]).
seq(5153, [all(string_concat([90,32], "\x1c5\ Z", []))]).
seq(5154, [upcase_atom('A\x0\\x660\\xb5\,Z', a)]).
seq(5155, [term_string(T, "X = 'A b'")]).
seq(5156, [atomic_list_concat(L, _, 'abab')]).
seq(5157, [split_string(['a','_',' ',' ',' ',' ','b'], " ", " ", L)]).
seq(5158, [split_string('[]', "", "\s\t\n", L)]).
seq(5159, [atomic_list_concat([a,f(x)], R)]).
seq(5160, [all(sub_string('\xfb01\\xb5\\xa0\.\xc9\\\', 1, 0, _, _))]).
seq(5161, [split_string(['.',' ',' ','\x9\','\x9\'], " ", "", L)]).
seq(5162, [all(sub_string('\xff\-\x2160\\xfb01\', 3, 5, 0, 1))]).
seq(5163, [all(atom_concat(123, "/path/to/x.pl", ''))]).
seq(5164, [string_lower({}, _)]).
seq(5165, [all(code_type(59027, digit(16)))]).
seq(5166, [downcase_atom('AbZ1a ', a)]).
seq(5167, [string_lower(['0','\x3c2\'], _)]).
seq(5168, [all(char_type('\x2e6f\', upper))]).
seq(5169, [term_string(T, "X = 'A b'")]).
seq(5170, [upcase_atom([49,39,49,90,46,49], _)]).
seq(5171, [term_to_atom(T, '/* c')]).
seq(5172, [all(char_type('\xa900\', paren(C)))]).
seq(5173, [atomic_list_concat([_,f(x),_], R)]).
seq(5174, [atomic_list_concat([a], 'hello world', R)]).
seq(5175, [number_string(N, "0.0e-400")]).
seq(5176, [term_string(T, "X = 'A b'", [variable_names(V)])]).
seq(5177, [atomic_list_concat(L, ab, [8490,46,160,95])]).
seq(5178, [atomic_list_concat([_], -, R)]).
seq(5179, [term_to_atom(T, '- (1)')]).
seq(5180, [term_to_atom(T, 'foo(')]).
seq(5181, [format_atom_('~3c', [], A)]).
seq(5182, [compare(O, "", '')]).
seq(5183, [compare(O, 123, 1.5)]).
seq(5184, [split_string("+b\xff\", " ", "ab", L)]).
seq(5185, [all(string_concat('\\1A00', ' 1Z', [-1]))]).
seq(5186, [normalize_space(atom(A), '1bA_1')]).
seq(5187, [compare(O, ['\'','\x212a\','\x2160\','\xdf\','a','\x85\'], "'q'")]).
seq(5188, [all(char_type('\xd7\', lower(U)))]).
seq(5189, [term_to_atom(N, '0o17')]).
seq(5190, [all(text_concat(X, Y, 'hello world'))]).
seq(5191, [number_codes(N, ".5")]).
seq(5192, [split_string('[]', " ", "ab", L)]).
seq(5193, [name('[]', L)]).
seq(5194, [atomic_list_concat([1,f(x)], R)]).
seq(5195, [upcase_atom("b.", abc)]).
seq(5196, [all(sub_string('\xff\\x3a3\,', 100, 3, 5, 1))]).
seq(5197, [all(sub_atom('A', 3, 1, 100, 1))]).
seq(5198, [normalize_space(atom(A), 99999999999999999999)]).
seq(5199, [all(sub_string('\xe9\\x85\_-\x3a3\\x3c2\', 100, 100, 0, 1))]).
seq(5200, [string('')]).
seq(5201, [compare(O, '', 'X_1')]).
seq(5202, [all(code_type(95, thousands_sep))]).
seq(5203, [format_atom_('~e', [a,3.5,'\x4e2d\'], A)]).
seq(5204, [all(sub_atom(['\x2160\','\x1f600\','1','\x9\','\\','\x17f\','-'], -1, -1, 1, 1))]).
seq(5205, [all(sub_string("  pad  ", -1, 0, 1, ''))]).
seq(5206, [atomic_list_concat([_,f(x),1,"\xa\.\x9\Z"], R)]).
seq(5207, [all(text_concat('a.b.c', Y, 'aaa'))]).
seq(5208, [split_string([], "0_\x130\", " ", L)]).
seq(5209, [split_string(['\x9\','-','\x2028\','\x4e2d\'], " ", "0x1A", L)]).
seq(5210, [string_chars('', L)]).
seq(5211, [term_to_atom(T, '{x,y}')]).
seq(5212, [all(sub_atom("", 2, 5, 2, '-12.5e3'))]).
seq(5213, [all(string_concat(X, [a|_], [8232,133,46,10,90,49,453]))]).
seq(5214, [all(text_concat('', ['a','b','a','b'], 'aaa'))]).
seq(5215, [split_string("", ".", "\s\t\n", L)]).
seq(5216, [format_atom_('~z', [3.5], A)]).
seq(5217, [all(atom_concat('hello world', Y, '\x212a\\x9\\x17f\\x17f\\x9\'))]).
seq(5218, [name(-7, L)]).
seq(5219, [all(sub_atom(['\x3a3\','\x2160\'], -1, 2, 0, "\xe9\\xa0\"))]).
seq(5220, [atomic_list_concat(L, 1, "  pad  ")]).
seq(5221, [collation_key('\xe9\\x130\1_A\x660\', K)]).
seq(5222, [all(text_concat(['a','b','c'], "_\xa\", Z))]).
seq(5223, [string_upper('', abc)]).
seq(5224, [term_to_atom(f(X, 'A', "   Z 0", "b c", Y, X), A)]).
seq(5225, [number_codes(N, "12.")]).
seq(5226, [string_lower('a.b.c', a)]).
seq(5227, [number_string(N, "abc")]).
seq(5228, [all(sub_atom(".\x2160\\x3c2\\x1f600\", 100, 0, 2, ''))]).
seq(5229, [collation_key(' Aba \'', K)]).
seq(5230, [all(string_concat(1.5, '\x9\._ ', "bZ "))]).
seq(5231, [collation_key('\xa\A\x9\.Z', K)]).
seq(5232, [format_atom_('~@', [[quoted(true)],a,3], A)]).
seq(5233, [split_string("\x1f600\\x3a3\\x1c5\\xc9\\x85\\x301\", "", " ", L)]).
seq(5234, [all(sub_atom("Z'\xa\", 100, 0, _, a))]).
seq(5235, [term_to_atom(f(X, 'A', "\xe9\A\xff\\x3a3\", "b c", Y, X), A)]).
seq(5236, [atomic_list_concat([a,f(x),1], R)]).
seq(5237, [all(sub_string('\'b', B, L, A, 'a\xdf\A'))]).
seq(5238, [string_codes(S, '/path/to/x.pl')]).
seq(5239, [all(sub_string('', B, L, A, _))]).
seq(5240, [compare(O, 'aaa', '. 0Z\'\xa\_')]).
seq(5241, [atomic_list_concat(L, ab, f(a))]).
seq(5242, [all(code_type(123, lower(U)))]).
seq(5243, [atomic_list_concat(L, ',', '0\x9\\xa\')]).
seq(5244, [split_string("abab", "/", "ab", L)]).
seq(5245, [all(atom_concat(X, 99999999999999999999, "\xa\\x1c5\0\x130\_-"))]).
seq(5246, [term_string(T, '{x,y}', [variable_names(V)])]).
seq(5247, [all(sub_atom({}, 1, _, -1, 1))]).
seq(5248, [format_atom_('~+~w~+', [], A)]).
seq(5249, [compare(O, '\xe9\A', 1.0e10)]).
seq(5250, [atom_length('hello world', a)]).
seq(5251, [all(sub_atom(" \x130\\x3c2\\x301\\x212a\", 2, 100, 5, a))]).
seq(5252, [format_atom_('~2d', [1], A)]).
seq(5253, [atomic_list_concat(L, 1, [','])]).
seq(5254, [collation_key("aaa", K)]).
seq(5255, [all(string_concat(X, '\'q\'', []))]).
seq(5256, [all(code_type(-1, csym))]).
seq(5257, [downcase_atom('abab', _)]).
seq(5258, [all(sub_string("/path/to/x.pl", 5, 0, 3, _))]).
seq(5259, [atom_chars(['\'','\xa\',' ','_','1'], L)]).
seq(5260, [collation_key(1.5, K)]).
seq(5261, [all(code_type(147481, upper(L)))]).
seq(5262, [all(sub_string([1,a], 3, _, 100, ""))]).
seq(5263, [all(sub_string('\x85\\xb5\\x17f\\\', 1, 3, 1, _))]).
seq(5264, [all(code_type(6158, white))]).
seq(5265, [split_string("  pad  ", ".", "\s\t\n", L)]).
seq(5266, [all(atom_concat(X, 'b\xa\0', "a.b.c"))]).
seq(5267, [atom_number(A, _)]).
seq(5268, [string(f(a))]).
seq(5269, [normalize_space(atom(A), " b")]).
seq(5270, [format_atom_('~50f', [99999999999999999999], A)]).
seq(5271, [atom_codes('0x1A', L)]).
seq(5272, [all(code_type(188, decimal_point))]).
seq(5273, [atomic_list_concat(L, ab, {})]).
seq(5274, [collation_key(" 'Z\xdf\A", K)]).
seq(5275, [atomic_list_concat(L, 1, 123)]).
seq(5276, [all(char_type('\xff10\', thousands_sep))]).
seq(5277, [atomic_list_concat(L, ',', 'a.b.c')]).
seq(5278, [split_string('-12.5e3', "ab", "", L)]).
seq(5279, [atomic_list_concat([], R)]).
seq(5280, [all(char_type('\x205f\', space))]).
seq(5281, [collation_key(1.5, K)]).
seq(5282, [all(text_concat(X, Y, "aaa"))]).
seq(5283, [all(sub_atom("\xa\Z\\\\", 100, -1, 1, _))]).
seq(5284, [all(sub_atom([32,128512,43,0,10], B, L, A, ""))]).
seq(5285, [all(sub_string('01 \x9\\\ \xa\', B, L, A, 1))]).
seq(5286, [all(string_concat(X, [32,32,112,97,100,32,32], '\x2028\\xc9\\x2028\'))]).
seq(5287, [downcase_atom(T, _)]).
seq(5288, [all(char_type('\x205f\', alpha))]).
seq(5289, [split_string('\x3c2\\x660\1a\xa0\\x85\-', " ", "", L)]).
seq(5290, [format_atom_('~W', [1r3], A)]).
seq(5291, [all(sub_atom({}, 2, 3, 3, 1))]).
seq(5292, [all(char_type('\x300\', csymf))]).
seq(5293, [split_string('aaa', "", "\s\t\n", L)]).
seq(5294, [normalize_space(atom(A), [])]).
seq(5295, [split_string('', " ", "a\x9\", L)]).
seq(5296, [atomic_list_concat(L, 'b', -7)]).
seq(5297, [compare(O, '_\x2160\\xc9\', 'a,b,,c')]).
seq(5298, [all(char_type(43264, digit(W)))]).
seq(5299, [all(code_type('\x212a\', to_lower(U)))]).
seq(5300, [atomic_list_concat(['_\'\x660\\x2028\\xff\',_], R)]).
seq(5301, [split_string(f(a), " ", "\s\t\n", L)]).
seq(5302, [number_codes(1.0e-10, L)]).
seq(5303, [all(char_type('\xbc\', csym))]).
seq(5304, [collation_key("", K)]).
seq(5305, [all(sub_string(['a','b','a','b'], 1, -1, 100, '  pad  '))]).
seq(5306, [all(sub_string('a  \\', _, 100, 1, _))]).
seq(5307, [term_string(f('$VAR'(3), "a.b.c", - 1, -(1), [a|T]), A)]).
seq(5308, [format_atom_('~+~w~+', [[104,105],_,1], A)]).
seq(5309, [all(string_concat(f(a), '\xa\\xa\ ', 'abc'))]).
seq(5310, [term_to_atom(N, '1\x200b\')]).
seq(5311, [downcase_atom("a.b.c", _)]).
seq(5312, [char_code(C, a)]).
seq(5313, [all(atom_concat(X, Y, 'aaa'))]).
seq(5314, [atomics_to_string([' \'Aa.b0', '0x1A'], S)]).
seq(5315, [all(sub_atom(1.0e10, B, L, A, 1))]).
seq(5316, [all(atom_concat('\xe9\\x130\a\x17f\', 'a,b,,c', Z))]).
seq(5317, [all(atom_concat([48,48,95,46], ['a','a','a'], Z))]).
seq(5318, [string_length('X_1', a)]).
seq(5319, [split_string('aaa', "/", "\s\t\n", L)]).
seq(5320, [all(sub_string("\x2028\_\xa0\", B, L, A, 1))]).
seq(5321, [format_atom_('~a~t~d~20|', [3.5,3.5,[quoted(true)]], A)]).
seq(5322, [string('_a\xff21\A')]).
seq(5323, [compare(O, 'hello world', 'Z_\xa\')]).
seq(5324, [atomic_list_concat([], R)]).
seq(5325, [split_string('\xa\ 0.ZA0', "", "", L)]).
seq(5326, [downcase_atom('-12.5e3', 3)]).
seq(5327, [all(char_type('\x2160\', alpha))]).
seq(5328, [read_term_from_atom('\xa\\x2160\\xb5\\x1c5\b,', T, _)]).
seq(5329, [split_string(99999999999999999999, _, "\s\t\n", L)]).
seq(5330, [term_string(f('$VAR'(3), "", - 1, -(1), [a|T]), A)]).
seq(5331, [term_string(f('$VAR'(3), "'", - 1, -(1), [a|T]), A)]).
seq(5332, [char_code(C, 181)]).
seq(5333, [all(sub_atom('Z  a1', B, L, A, '\x212a\\x85\'))]).
seq(5334, [number_codes(-0.0, L)]).
seq(5335, [format_atom_('~i~a', [write(z),write(z),3.5], A)]).
seq(5336, [all(char_type('\xa0\', to_lower(U)))]).
seq(5337, [all(atom_concat(X, '\xa\A', '\x130\'))]).
seq(5338, [all(atom_concat('/path/to/x.pl', "'\x9\_1", Z))]).
seq(5339, [collation_key(['\'',',','\x1c5\','\x1c5\'], K)]).
seq(5340, [all(code_type(9398, digit))]).
seq(5341, [format_atom_('~z', [], A)]).
seq(5342, [term_string(f('$VAR'(3), 'aaa', - 1, -(1), [a|T]), A)]).
seq(5343, [term_to_atom(T, "X = 'A b'")]).
seq(5344, [all(atom_concat("X_1", " 'bA\xa\..", 'a.b.c'))]).
seq(5345, [term_to_atom(T, '"str" - 0''a')]).
seq(5346, [all(sub_string([1,a], 5, 5, 100, _))]).
seq(5347, [collation_key("bZ\x9\Aa", K)]).
seq(5348, [term_to_atom(T, '"str" - 0''a')]).
seq(5349, [split_string("0x1A", ".", "ab", L)]).
seq(5350, [format_atom_('~f', [99999999999999999999], A)]).
seq(5351, [string_lower('\x3a3\\xff\', abc)]).
seq(5352, [number_codes(a, L)]).
seq(5353, [split_string(['0','x','1','A'], "/", "", L)]).
seq(5354, [atom_codes('aaa', L)]).
seq(5355, [atom_number(A, _)]).
seq(5356, [normalize_space(atom(A), f(a))]).
seq(5357, [atom_number(A, a)]).
seq(5358, [all(char_type(ab, digit))]).
seq(5359, [term_string(T, "-12.5e3", [variable_names(V)])]).
seq(5360, [all(sub_atom('b1 \\ aZ', B, L, A, '\' \''))]).
seq(5361, [all(sub_string('A', _, 3, 5, a))]).
seq(5362, [split_string('', ",", "", L)]).
seq(5363, [all(string_concat('a\'A\\', Y, f(a)))]).
seq(5364, [split_string([90,8544,92,223], ".", "\s\t\n", L)]).
seq(5365, [all(char_type('\x11823\', digit))]).
seq(5366, [all(char_type('\xab66\', end_of_line))]).
seq(5367, [split_string('\xa\\xb5\\x3c2\', "ab", "\s\t\n", L)]).
seq(5368, [downcase_atom('a.b.c', 3)]).
seq(5369, [all(sub_string(['b','a','Z','A','a','.'], _, -1, 5, 'a.b.c'))]).
seq(5370, [all(sub_atom('', 100, 5, _, a))]).
seq(5371, [atomic_list_concat(L, 1, 'Z\x660\\x9\\xfb01\')]).
seq(5372, [upcase_atom("'\\ Ab'", _)]).
seq(5373, [collation_key('', K)]).
seq(5374, [all(char_type('\x1d538\', to_lower(U)))]).
seq(5375, [all(sub_atom('', 3, 1, -1, _))]).
seq(5376, [all(sub_atom(' A0\\01_', 0, 2, _, ""))]).
seq(5377, [atomic_list_concat([], '\x1c5\', R)]).
seq(5378, [atomic_list_concat(L, ".", [201,128512,20013,20013,304,8490,233])]).
seq(5379, [all(code_type(72503, to_lower(U)))]).
seq(5380, [string_length('\xc9\,\x2160\Z\x1c5\\x2160\', abc)]).
seq(5381, [split_string('X_1', "/", " ", L)]).
seq(5382, [all(atom_concat([97,97,97], '', "hello world"))]).
seq(5383, [term_to_atom(N, '1\x200b\')]).
seq(5384, [format_atom_('~`-t~8||', [-1234567,3.5,[quoted(true)]], A)]).
seq(5385, [string_upper('-', 3)]).
seq(5386, [split_string([9,48,90], "", "ab", L)]).
seq(5387, [atom_number(A, 12)]).
seq(5388, [all(atom_concat('  pad  ', Y, "abab"))]).
seq(5389, [format_atom_('~z', ["xy",-1234567,3.5], A)]).
seq(5390, [all(sub_atom('\x9\', 1, 3, 100, 1))]).
seq(5391, [all(sub_string([], -1, -1, 2, '\x9\'))]).
seq(5392, [all(char_type('\xf94e\', lower(U)))]).
seq(5393, [all(char_type(159, white))]).
seq(5394, [all(char_type('\xe0\', lower))]).
seq(5395, [all(char_type('\x1d538\', decimal_point))]).
seq(5396, [all(sub_atom(' 1', 3, 3, 1, _))]).
seq(5397, [term_to_atom(N, '1\x200b\')]).
seq(5398, [split_string("", _, "\x0\+", L)]).
seq(5399, [all(sub_string(".b", B, L, A, _))]).
seq(5400, [downcase_atom('\\A', 3)]).
seq(5401, [atom_to_term('{x,y}', T, B)]).
seq(5402, [format_atom_('~g', [1], A)]).
seq(5403, [number_codes(N, "36'ZZ'")]).
seq(5404, [all(sub_string([104,101,108,108,111,32,119,111,114,108,100], 2, 0, 0, 1))]).
seq(5405, [compare(O, "", '\x301\\x3a3\\'.')]).
seq(5406, [all(atom_concat([45,49,50,46,53,101,51], 'a,b,,c', Z))]).
seq(5407, [compare(O, '\x0\b\xe9\', "")]).
seq(5408, [split_string('', "/", "ab", L)]).
seq(5409, [split_string("a,b,,c", ".", " ", L)]).
seq(5410, [atom_length('\xfb01\', abc)]).
seq(5411, [compare(O, ['\\'], '\xfb01\0\x0\\xb5\\x1c5\b-')]).
seq(5412, [all(char_type('\xe50\', quote))]).
seq(5413, [split_string('f(X, "y")', "/", "", L)]).
seq(5414, [all(code_type(191500, digit))]).
seq(5415, [all(sub_atom(['a','\xa\','\\'], 100, 5, _, 1))]).
seq(5416, [all(sub_string('', B, L, A, a))]).
seq(5417, [atomic_list_concat([' '], -, R)]).
seq(5418, [atomic_list_concat([1,f(x),_], R)]).
seq(5419, [all(sub_string('1\xa\', B, L, A, _))]).
seq(5420, [all(char_type(185, cntrl))]).
seq(5421, [term_string(T, '[1,2|T]', [variable_names(V)])]).
seq(5422, [all(sub_string('X_1', 3, 100, _, "X_1"))]).
seq(5423, [all(string_concat('\x660\\xff\', ' Zb 1Z', Z))]).
seq(5424, [all(string_concat(X, "_A ", [1,a]))]).
seq(5425, [downcase_atom('-12.5e3', _)]).
seq(5426, [split_string('', "  pad  ", "\s\t\n", L)]).
seq(5427, [atom_to_term('a + b * c', T, B)]).
seq(5428, [atom_to_term('\'q\'', T, B)]).
seq(5429, [string_chars([a|_], L)]).
seq(5430, [format_atom_('~+~w~+', [], A)]).
seq(5431, [format_atom_('~:d', [[104,105],_,1], A)]).
seq(5432, [all(code_type(8233, ascii))]).
seq(5433, [number_string(N, "1r3")]).
seq(5434, [term_to_atom(T, "X = 'A b'")]).
seq(5435, [all(text_concat(X, Y, [43]))]).
seq(5436, [format_atom_('~:d', [], A)]).
seq(5437, [term_string(f('$VAR'(3), '\'q\'', - 1, -(1), [a|T]), A)]).
seq(5438, [read_term_from_atom('  pad  ', T, _)]).
seq(5439, [number_string(N, "0'a")]).
seq(5440, [all(char_type('\x2c9ca\', cntrl))]).
seq(5441, [number_string(N, "1r3")]).
seq(5442, [all(sub_string('b', B, L, A, "'q'"))]).
seq(5443, [format_atom_('~e', ["xy"], A)]).
seq(5444, [collation_key(",\\\xff21\\x4e2d\ ", K)]).
seq(5445, [format_atom_('~f', [], A)]).
seq(5446, [format_atom_('~D', [3.5], A)]).
seq(5447, [all(sub_atom(123, 100, 100, 1, _))]).
seq(5448, [atomic_list_concat(L, 1, "")]).
seq(5449, [term_string(f('$VAR'(3), 123, - 1, -(1), [a|T]), A)]).
seq(5450, [split_string("\x3c2\\xc9\\x130\\x1c5\\x9\\x1f600\a", "ab", "\s\t\n", L)]).
seq(5451, [number_codes(N, "1.8e308")]).
seq(5452, [all(char_type('\x2028\', csymf))]).
seq(5453, [all(code_type('[', end_of_line))]).
seq(5454, [atom_to_term('f(X, Y, X)', T, B)]).
seq(5455, [split_string([], "ab", "\s\t\n", L)]).
seq(5456, [all(string_concat(X, ['f','(','X',',',' ','"','y','"',')'], '  pad  '))]).
seq(5457, [all(sub_atom(['\x0\','-',' ','\xc9\','\x2160\','A','\x130\'], 0, 2, 1, _))]).
seq(5458, [split_string(-7, " ", " ", L)]).
seq(5459, [format_atom_('~i~a', [_], A)]).
seq(5460, [format_atom_('~e', [3.5,3.5], A)]).
seq(5461, [all(atom_concat([46,46], 'a\x9\', Z))]).
seq(5462, [collation_key([39,32,90,32,39,39], K)]).
seq(5463, [atomic_list_concat(L, ' ', [])]).
seq(5464, [term_string(T, 'foo(', [variable_names(V)])]).
seq(5465, [all(sub_string("\x660\_", 5, 100, 1, 1))]).
seq(5466, [format_atom_('~`-t~8||', [[104,105]], A)]).
seq(5467, [term_to_atom(T, "X = 'A b'")]).
seq(5468, [all(code_type(1024, xdigit(W)))]).
seq(5469, [split_string('.b\xa\\'', " ", "", L)]).
seq(5470, [format_atom_('~+~w~+', [[quoted(true)],[104,105],[104,105]], A)]).
seq(5471, [all(sub_string({}, -1, 5, _, _))]).
seq(5472, [format_atom_('~0f', [], A)]).
seq(5473, [all(code_type(127280, upper(L)))]).
seq(5474, [format_atom_('~3e', [3.5,3], A)]).
seq(5475, [all(char_type('\x20000\', paren(C)))]).
seq(5476, [upcase_atom(f(a), abc)]).
seq(5477, [all(code_type(8544, xdigit(W)))]).
seq(5478, [format_atom_('~50f', [99999999999999999999,"xy"], A)]).
seq(5479, [term_string(f('$VAR'(3), "1\xe9\\x9\\x0\", - 1, -(1), [a|T]), A)]).
seq(5480, [string_upper(' \'', _)]).
seq(5481, [atomics_to_string(["1Z100", "abab"], S)]).
seq(5482, [atom_codes('-\x9\\x9\', L)]).
seq(5483, [all(string_concat(X, {}, f(a)))]).
seq(5484, [string_lower('X_1', a)]).
seq(5485, [term_string(T, '"str" - 0''a')]).
seq(5486, [string_length('Ab_\x9\\\\xa\b', a)]).
seq(5487, [all(sub_string("f(X, \"y\")", 3, 1, 3, "_1"))]).
seq(5488, [atomic_list_concat(L, ab, '0Z \xa\Z \'')]).
seq(5489, [number_string(N, "abc")]).
seq(5490, [all(atom_concat(X, Y, -7))]).
seq(5491, [atomic_list_concat(L, 'b', "0x1A")]).
seq(5492, [all(code_type(-1, lower))]).
seq(5493, [all(sub_string('-12.5e3', _, -1, 3, 1))]).
seq(5494, [atom_chars('\\ \'', L)]).
seq(5495, [all(code_type(148341, decimal_point))]).
seq(5496, [downcase_atom('a.b.c', _)]).
seq(5497, [collation_key("abab", K)]).
seq(5498, [all(char_type('\x1c4\', code(K)))]).
seq(5499, [all(atom_concat(X, "1", 1.5))]).
seq(5500, [number_codes(N, "%c\xa\3")]).
seq(5501, [split_string('\'q\'', ",", "'q'", L)]).
seq(5502, [all(sub_string({}, B, L, A, "."))]).
seq(5503, [collation_key({}, K)]).
seq(5504, [atomic_list_concat([_], '', R)]).
seq(5505, [split_string('a_ ', _, "f(X, \"y\")", L)]).
seq(5506, [term_string(f('$VAR'(3), -7, - 1, -(1), [a|T]), A)]).
seq(5507, [number_string(N, "16'FF'")]).
seq(5508, [all(sub_string("-12.5e3", 3, 100, 0, _))]).
seq(5509, [all(sub_string('\\\x130\\x660\\x660\', 1, 0, 5, _))]).
seq(5510, [number_codes(a, L)]).
seq(5511, [all(sub_atom('a', 1, _, -1, _))]).
seq(5512, [all(sub_atom("aaa", 100, _, 1, _))]).
seq(5513, [atomic_list_concat([_,a], -, R)]).
seq(5514, [number_string(N, "0o17")]).
seq(5515, [all(string_concat(X, Y, {}))]).
seq(5516, [all(code_type('\x4e00\', space))]).
seq(5517, [downcase_atom('\xa\', 3)]).
seq(5518, [atomic_list_concat([], -, R)]).
seq(5519, [format_atom_('~d', [], A)]).
seq(5520, [split_string('.A000_', ",", "", L)]).
seq(5521, [all(sub_atom('\xff\\xa0\\xe9\\xff21\\x2160\\x3c2\\x0\', B, L, A, ""))]).
seq(5522, [atom_number('\x663\', N)]).
seq(5523, [atomic_list_concat([a], R)]).
seq(5524, [all(sub_string('    bA', B, L, A, "_"))]).
seq(5525, [compare(O, '_Z.A b\'', 'a.b.c')]).
seq(5526, [term_to_atom(T, 'f(,)')]).
seq(5527, [compare(O, "hello world", "f(X, \"y\")")]).
seq(5528, [split_string('abc', ",", "", L)]).
seq(5529, [all(sub_atom("_", B, L, A, _))]).
seq(5530, [compare(O, [], 99999999999999999999)]).
seq(5531, [all(sub_atom("\x301\+\x3c2\.", 3, 5, 3, _))]).
seq(5532, [all(sub_atom('\x4e2d\', 3, -1, 100, _))]).
seq(5533, [atomic_list_concat(L, ' ', 'Z')]).
seq(5534, [collation_key([], K)]).
seq(5535, [all(char_type('\x1275\', xdigit(W)))]).
seq(5536, [collation_key([97,44,98,44,44,99], K)]).
seq(5537, [number_codes(N, "1.8e308")]).
seq(5538, [atom_number('0\'\'', N)]).
seq(5539, [collation_key([102,40,88,44,32,34,121,34,41], K)]).
seq(5540, [all(code_type(255, xdigit(W)))]).
seq(5541, [all(code_type(255, thousands_sep))]).
seq(5542, [atom_length('abab', _)]).
seq(5543, [number_codes(N, " 12")]).
seq(5544, [all(char_type('\x14441\', digit(16)))]).
seq(5545, [all(text_concat(X, ' b_\x9\.', 'aaa'))]).
seq(5546, [atomic_list_concat([f(x),'\'q\'',"\x9\_ \xa\\\a ",1], -, R)]).
seq(5547, [all(sub_string(['b','1','\x130\','\x3c2\','\x130\'], 2, _, 2, _))]).
seq(5548, [term_string(T, 'a + b * c', [variable_names(V)])]).
seq(5549, [atom_chars("/path/to/x.pl", L)]).
seq(5550, [all(string_concat('\x2160\\x1f600\\xb5\\xb5\.a,', "Z..\\A", Z))]).
seq(5551, [atomic_list_concat([], -, R)]).
seq(5552, [atomic_list_concat(L, 1, ['\'','q','\''])]).
seq(5553, [all(sub_atom("hello world", 1, 5, 3, 1))]).
seq(5554, [all(sub_string('\'q\'', 3, 1, _, a))]).
seq(5555, [all(char_type('\x483\', graph))]).
seq(5556, [normalize_space(atom(A), [-1])]).
seq(5557, [all(sub_atom('aaa', 3, -1, 0, 1))]).
seq(5558, [compare(O, "  pad  ", [a|_])]).
seq(5559, [all(char_type('(', white))]).
seq(5560, [all(sub_string('', -1, -1, 100, ""))]).
seq(5561, [atomic_list_concat(L, '', ['\xff\','Z','a'])]).
seq(5562, [number_codes(N, "%c\xa\3")]).
seq(5563, [compare(O, [45,90], '0x1A')]).
seq(5564, [atomic_list_concat([a,_,a,"/path/to/x.pl"], 'abc', R)]).
seq(5565, [compare(O, 1r3, '.1\x9\')]).
seq(5566, [atomic_list_concat([1], '', R)]).
seq(5567, [all(sub_string("", 3, 3, _, 'a.b.c'))]).
seq(5568, [format_atom_('~c', [3,3,_], A)]).
seq(5569, [term_to_atom(N, '')]).
seq(5570, [format_atom_('~t~2f~t~9||', [3,"xy"], A)]).
seq(5571, [all(sub_string([10,98,98], B, L, A, "ba"))]).
seq(5572, [all(atom_concat("X_1", Y, "'aZ"))]).
seq(5573, [all(sub_string([97,44,98,44,44,99], B, L, A, _))]).
seq(5574, [atom_to_term("a.b.c", T, B)]).
seq(5575, [all(sub_string(99999999999999999999, B, L, A, 1))]).
seq(5576, [all(char_type('\xfffd\', alnum))]).
seq(5577, [format_atom_('~p', [[quoted(true)],1r3], A)]).
seq(5578, [all(string_concat(X, '100+Z,', ['\xfb01\','+',' ','\xff21\',' ','\x660\']))]).
seq(5579, [all(code_type(a, thousands_sep))]).
seq(5580, [atom_length('a,b,,c', 3)]).
seq(5581, [collation_key('\\a\x2160\Z\xdf\', K)]).
seq(5582, [all(sub_atom("hello world", 3, 5, -1, "+"))]).
seq(5583, [all(string_concat('a.b.c', Y, "bA0\xa\"))]).
seq(5584, [split_string(-7, "/", " ", L)]).
seq(5585, [atomic_list_concat(L, '', '.\xa\a\xa\\xa\\\a')]).
seq(5586, [split_string(['\''], "X_1", "\s\t\n", L)]).
seq(5587, [all(sub_atom(".\xa\b", 5, -1, _, 'hello world'))]).
seq(5588, [compare(O, '0b ', 1r3)]).
seq(5589, [compare(O, '0\xa\\xa\', ['0','x','1','A'])]).
seq(5590, [downcase_atom('1\xa0\ \x301\', _)]).
seq(5591, [collation_key([1114112], K)]).
seq(5592, [split_string('a.b.c', ",", "", L)]).
seq(5593, [all(char_type('\x2029\', end_of_line))]).
seq(5594, [all(char_type('\xd7\', period))]).
seq(5595, [all(code_type(454, prolog_var_start))]).
seq(5596, [all(sub_atom('\\.a\xa\ ', 5, 0, 3, '.'))]).
seq(5597, [all(text_concat(['\\','\xfb01\',',','-'], '', Z))]).
seq(5598, [collation_key([32,32,112,97,100,32,32], K)]).
seq(5599, [split_string(['.','\\','\\'], _, "ab", L)]).
seq(5600, [all(sub_string("Z\x9\", 3, 3, _, a))]).
seq(5601, [string_length(1r3, abc)]).
seq(5602, [all(sub_string(['a','a','a'], 5, 0, 100, 1))]).
seq(5603, [atomic_list_concat(L, 'f(X, "y")', '')]).
seq(5604, [all(char_type(ab, alnum))]).
seq(5605, [all(atom_concat('\xff21\Z\x4e2d\\x2028\', -7, Z))]).
seq(5606, [char_code(C, a)]).
seq(5607, [all(char_type('\x1280a\', prolog_identifier_continue))]).
seq(5608, [all(string_concat(X, ['\\','b','\\'], "AZ\xa\a \\a"))]).
seq(5609, [all(string_concat(X, Y, [44,45,233]))]).
seq(5610, [all(code_type(65, ascii))]).
seq(5611, [all(code_type(-1, xdigit(W)))]).
seq(5612, [all(sub_string([1,a], B, L, A, 1))]).
seq(5613, [all(char_type(' ', upper(L)))]).
seq(5614, [all(sub_atom("", 100, _, -1, ''))]).
seq(5615, [split_string('', "/", "", L)]).
seq(5616, [all(sub_string('abc', B, L, A, _))]).
seq(5617, [all(string_concat(X, Y, ""))]).
seq(5618, [upcase_atom('a\x9\b\x9\.', a)]).
seq(5619, [split_string("  pad  ", " ", "ab", L)]).
seq(5620, [term_to_atom(N, '-12')]).
seq(5621, [all(atom_concat(1.5, "", "a "))]).
seq(5622, [all(code_type(139394, xdigit(W)))]).
seq(5623, [all(code_type(65343, to_lower(U)))]).
seq(5624, [all(code_type(-1, space))]).
seq(5625, [all(sub_string("  pad  ", 3, 3, 5, a))]).
seq(5626, [split_string([45,49,50,46,53,101,51], "", "\x17f\\xa0\", L)]).
seq(5627, [all(sub_string('a,b,,c', 0, 2, 3, "abab"))]).
seq(5628, [all(char_type('\x3d2\', digit(W,16)))]).
seq(5629, [upcase_atom(' \\ \x9\ ', _)]).
seq(5630, [atomic_list_concat([], 'a.b.c', R)]).
seq(5631, [format_atom_('~t~w~10||', [], A)]).
seq(5632, [string_length('a.b.c', a)]).
seq(5633, [format_atom_('~c', ["xy",[quoted(true)]], A)]).
seq(5634, [collation_key(1r3, K)]).
seq(5635, [all(string_concat(X, Y, '\\'))]).
seq(5636, [number_string(N, "abc")]).
seq(5637, [upcase_atom('\',-\x17f\', _)]).
seq(5638, [number_codes(N, "1.0Inf")]).
seq(5639, [number_codes(N, "1\x200b\")]).
seq(5640, [compare(O, "\x85\\x130\\x17f\", "-12.5e3")]).
seq(5641, [all(text_concat(X, Y, 'f(X, "y")'))]).
seq(5642, [all(code_type(57344, end_of_line))]).
seq(5643, [collation_key("abab", K)]).
seq(5644, [all(char_type('\x2044\', graph))]).
seq(5645, [compare(O, '.1', 1.5)]).
seq(5646, [atom_to_term('[1,2|T]', T, B)]).
seq(5647, [string_lower(['-','1','2','.','5','e','3'], _)]).
seq(5648, [all(sub_atom(1r3, -1, 0, 5, a))]).
seq(5649, [collation_key('-12.5e3', K)]).
seq(5650, [name(N, "A")]).
seq(5651, [atomic_list_concat(L, ',', '10\xa\ __')]).
seq(5652, [atom_number(A, -0.0)]).
seq(5653, [term_string(T, '[1,2|T]', [variable_names(V)])]).
seq(5654, [all(sub_atom('+. \x2160\1', -1, 2, _, a))]).
seq(5655, [format_atom_('~+~w~+', [[quoted(true)],'A b',3], A)]).
seq(5656, [split_string(".\x212a\", ",", "", L)]).
seq(5657, [compare(O, ['a',',','b',',',',','c'], [])]).
seq(5658, [all(sub_atom('\x1f600\a\xa\\x0\\xe9\\xfb01\\x0\', 3, 100, 100, _))]).
seq(5659, [all(char_type('\x200c\', to_lower(U)))]).
seq(5660, [split_string([1,a], "", "\x660\ ", L)]).
seq(5661, [split_string(123, "", " ", L)]).
seq(5662, [all(sub_string([1114112], 1, 2, 2, _))]).
seq(5663, [all(atom_concat('_.aZ_', Y, '1\xa\A\xa\Z\x9\b'))]).
seq(5664, [all(string_code(3, ['a',',','b',',',',','c'], C))]).
seq(5665, [all(sub_string('X_1', 3, 5, 0, _))]).
seq(5666, [atomic_list_concat(L, ',', "a.b.c")]).
seq(5667, [atomic_list_concat(L, 1, '')]).
seq(5668, [number_codes(N, "-1.5NaN")]).
seq(5669, [all(sub_string('\xa\\x9\', 0, 3, 100, _))]).
seq(5670, [atomic_list_concat(L, ".", [47,112,97,116,104,47,116,111,47,120,46,112,108])]).
seq(5671, [all(string_concat(X, 'f(X, "y")', Z))]).
seq(5672, [compare(O, "\xfb01\'", ['A','\\',' '])]).
seq(5673, [term_string(T, "\xff\\xff21\")]).
seq(5674, [all(code_type(181, graph))]).
seq(5675, [all(sub_string('A._.', B, L, A, _))]).
seq(5676, [all(sub_atom("b'", 2, 2, 2, a))]).
seq(5677, [split_string("Z..\\\xa\", "", "\s\t\n", L)]).
seq(5678, [compare(O, '', "_b")]).
seq(5679, [all(sub_atom(1r3, 100, 3, 5, _))]).
seq(5680, [string_lower([97,90,98,92,9,95,98], 3)]).
seq(5681, [number_string(N, ".5")]).
seq(5682, [all(code_type(-1, thousands_sep))]).
seq(5683, [all(code_type(8486, upper(L)))]).
seq(5684, [term_to_atom(f(X, 'A', 'abab', "b c", Y, X), A)]).
seq(5685, [all(atom_concat('\x3a3\Z\x4e2d\', Y, ' '))]).
seq(5686, [number_string(N, "3 foo")]).
seq(5687, [atomic_list_concat([1,_,1], R)]).
seq(5688, [format_atom_('~z', ['\x4e2d\',[quoted(true)],1], A)]).
seq(5689, [all(char_type('!', space))]).
seq(5690, [atom_number('-  3', N)]).
seq(5691, [atom_chars('\'q\'', L)]).
seq(5692, [term_string(T, '_G1+_')]).
seq(5693, [format_atom_('~16R', [], A)]).
seq(5694, [compare(O, '\xa\ \xa\\x4e2d\\x3c2\', {})]).
seq(5695, [all(char_type(ab, end_of_line))]).
seq(5696, [split_string([1,a], "", "ab", L)]).
seq(5697, [atomic_list_concat([f(x),f(x),1,a], R)]).
seq(5698, [all(atom_concat('  pad  ', 'hello world', Z))]).
seq(5699, [atom_length(1.0e10, 3)]).
seq(5700, [atom_to_term('f(X, Y, X)', T, B)]).
seq(5701, [all(char_type('\x10000\', prolog_identifier_continue))]).
seq(5702, [string_length('1\\0.b', 3)]).
seq(5703, [all(code_type(64256, thousands_sep))]).
seq(5704, [format_atom_('~*c', [1,-1234567,'A b'], A)]).
seq(5705, [name(',0,\x0\\x4e2d\\xc9\', L)]).
seq(5706, [collation_key('/path/to/x.pl', K)]).
seq(5707, [all(char_type(ab, end_of_line))]).
seq(5708, [format_atom_('~~~n', [-1234567,3.5,1r3], A)]).
seq(5709, [collation_key([65,39,10], K)]).
seq(5710, [term_to_atom(T, 'foo(')]).
seq(5711, [collation_key("b\x660\.\x3a3\\xa0\", K)]).
seq(5712, [all(string_concat(X, 'Z0A00\x9\', [8232]))]).
seq(5713, [number_codes(-0.0, L)]).
seq(5714, [all(char_type(ab, prolog_identifier_continue))]).
seq(5715, [atom_number('/**/3', N)]).
seq(5716, [all(sub_atom([90,48,95,95,49,46], 3, 5, 100, _))]).
seq(5717, [all(text_concat(X, Y, '\xb5\1\xdf\\x17f\'))]).
seq(5718, [format_atom_('~0f', ['\x4e2d\'], A)]).
seq(5719, [all(atom_concat(X, " \x9\._\x9\", [97,97,97]))]).
seq(5720, [all(text_concat(X, "", "\x0\"))]).
seq(5721, [split_string(' \x9\A', " ", " ", L)]).
seq(5722, [compare(O, ['0','a','\xa\','A','\x9\'], '\xdf\')]).
seq(5723, [format_atom_('~?', [1r3,1r3,a], A)]).
seq(5724, [all(sub_string('.', 2, 3, _, 1))]).
seq(5725, [number_string(N, "12 ")]).
seq(5726, [atomic_list_concat([f(x),a], R)]).
seq(5727, [all(sub_string('\xa\A-\x4e2d\\x85\\x3a3\', _, 3, 100, _))]).
seq(5728, [compare(O, [102,40,88,44,32,34,121,34,41], [a|_])]).
seq(5729, [all(sub_atom("_.ZA1_", 5, 0, -1, a))]).
seq(5730, [all(text_concat('[]', 99999999999999999999, Z))]).
seq(5731, [all(char_type('A', white))]).
seq(5732, [all(code_type(255, paren(C)))]).
seq(5733, [all(sub_atom("", B, L, A, _))]).
seq(5734, [atomic_list_concat([], R)]).
seq(5735, [number_codes(N, "-1.5NaN")]).
seq(5736, [collation_key("hello world", K)]).
seq(5737, [atom_number('123456789012345678901234567890', N)]).
seq(5738, [collation_key('', K)]).
seq(5739, [format_atom_('~t~a~t~11+|', [], A)]).
seq(5740, [format_atom_('~W', [a], A)]).
seq(5741, [split_string([65], "ab", "\s\t\n", L)]).
seq(5742, [split_string('\xa\', "'q'", "ab", L)]).
seq(5743, [split_string('', ".", "", L)]).
seq(5744, [all(code_type(65535, upper(L)))]).
seq(5745, [all(code_type(31, space))]).
seq(5746, [string_upper(' \xa\ 1', 3)]).
seq(5747, [term_to_atom(N, 'abc')]).
seq(5748, [number_codes(1.0e22, L)]).
seq(5749, [all(sub_atom(['\x2160\','\x130\','\xa0\','\x130\','\x2160\','a'], 3, 5, -1, "abc"))]).
seq(5750, [number_codes(12, L)]).
seq(5751, [all(atom_concat('X_1', '  pad  ', ['\x9\',' ','\'','Z']))]).
seq(5752, [split_string([], ",", "\s\t\n", L)]).
seq(5753, [split_string('\x0\\xdf\\xc9\\xff21\\xdf\.\x301\', _, "a,b,,c", L)]).
seq(5754, [all(string_code(1, '', C))]).
seq(5755, [all(sub_string("\x660\b\x3c2\\x9\\xa\ ", _, 1, 0, _))]).
seq(5756, [split_string("-12.5e3", ",", "", L)]).
seq(5757, [atomic_list_concat([], -, R)]).
seq(5758, [all(code_type(9398, cntrl))]).
seq(5759, [all(char_type(8260, prolog_atom_start))]).
seq(5760, [atomic_list_concat(L, '0x1A', 1.0e10)]).
seq(5761, [number_codes(99999999999999999999, L)]).
seq(5762, [all(char_type('\xff21\', prolog_identifier_continue))]).
seq(5763, [all(string_concat("aaa", "\\", Z))]).
seq(5764, [all(char_type(183, xdigit(W)))]).
seq(5765, [term_string(T, '[1,2|T]', [variable_names(V)])]).
seq(5766, [number_string(N, "-12")]).
seq(5767, [format_atom_('~3c', [], A)]).
seq(5768, [format_atom_('~g', [99999999999999999999,_,'\x4e2d\'], A)]).
seq(5769, [string_upper('abc', abc)]).
seq(5770, [collation_key('\\\x9\aA \'Z', K)]).
seq(5771, [all(char_type(ab, alnum))]).
seq(5772, [all(sub_atom("Ab'  .", B, L, A, _))]).
seq(5773, [collation_key([97,98,99], K)]).
seq(5774, [split_string('[]', " ", "b", L)]).
seq(5775, [all(string_concat(X, Y, ""))]).
seq(5776, [collation_key({}, K)]).
seq(5777, [all(atom_concat('', Y, '  pad  '))]).
seq(5778, [term_string(T, 'f(X, Y, X)')]).
seq(5779, [atomic_list_concat(L, ' ', "\x3c2\\xdf\Z\x660\0\\")]).
seq(5780, [all(char_type('\x2200\', end_of_line))]).
seq(5781, [compare(O, 99999999999999999999, 1.5)]).
seq(5782, [all(char_type('\x3007\', digit(16)))]).
seq(5783, [format_atom_('~e', [], A)]).
seq(5784, [atomic_list_concat([1,f(x),1,'_Z\\_ '], R)]).
seq(5785, [all(sub_atom([-1], B, L, A, "\xe9\\xff21\"))]).
seq(5786, [all(sub_string(" a1aA0", 100, 5, 3, a))]).
seq(5787, [atomic_list_concat(L, 1, "")]).
seq(5788, [all(string_concat([-1], Y, ''))]).
seq(5789, [atomic_list_concat(L, ',', "-12.5e3")]).
seq(5790, [format_atom_('~f', [3], A)]).
seq(5791, [all(sub_atom("\x3a3\\x301\Z", 5, 2, _, 1))]).
seq(5792, [compare(O, '', '')]).
seq(5793, [all(char_type('\x17cf3\', digit))]).
seq(5794, [format_atom_('~a~t~d~20|', ['A b'], A)]).
seq(5795, [compare(O, "", "")]).
seq(5796, [all(sub_atom(1r3, 100, 100, -1, 1))]).
seq(5797, [all(text_concat('Za \x9\a', 'A \'', [48,39,49,10,10]))]).
seq(5798, [all(char_type('\x3f5\', digit))]).
seq(5799, [all(char_type('\xff10\', punct))]).
seq(5800, [all(char_type('\x370\', newline))]).
seq(5801, [term_string(T, '"str" - 0''a')]).
seq(5802, [format_atom_('~a', [[104,105],a,a], A)]).
seq(5803, [all(sub_atom({}, 2, 3, 100, 'X_1'))]).
seq(5804, [collation_key('1', K)]).
seq(5805, [atom_chars('_\xff\\x301\', L)]).
seq(5806, [split_string("hello world", "ab", "", L)]).
seq(5807, [split_string([383,65,962,97,304,97], "/", "\s\t\n", L)]).
seq(5808, [all(sub_atom('1', B, L, A, "1"))]).
seq(5809, [all(sub_atom('X_1', B, L, A, _))]).
seq(5810, [collation_key(-7, K)]).
seq(5811, [string_length(-7, abc)]).
seq(5812, [term_string(T, 'a. b')]).
seq(5813, [split_string('', "", " ", L)]).
seq(5814, [atomic_list_concat(L, '  pad  ', 'f(X, "y")')]).
seq(5815, [format_atom_('~50f', [a,1], A)]).
seq(5816, [all(sub_atom('aaa', 2, 1, 3, a))]).
seq(5817, [string_lower([1114112], _)]).
seq(5818, [term_string(f('$VAR'(3), "aaa", - 1, -(1), [a|T]), A)]).
seq(5819, [term_to_atom(f(X, 'A', 'X_1', "b c", Y, X), A)]).
seq(5820, [all(string_concat(['\x9\','1'], Y, ""))]).
seq(5821, [number_string(N, "1\x200b\")]).
seq(5822, [atomic_list_concat(L, ' ', [])]).
seq(5823, [downcase_atom([95,92,10,32,98,97,92], _)]).
seq(5824, [format_atom_('~a', [3,"xy"], A)]).
seq(5825, [number_string(N, "1r3")]).
seq(5826, [all(code_type(103395, digit(10)))]).
seq(5827, [split_string('\xa\', "", "ab", L)]).
seq(5828, [all(sub_atom("\\b\xa\ ", 100, 3, 100, 1))]).
seq(5829, [number_codes(_, L)]).
seq(5830, [split_string('', "", "", L)]).
seq(5831, [atomic_list_concat(L, ',', T)]).
seq(5832, [all(code_type(920, punct))]).
seq(5833, [all(sub_atom("f(X, \"y\")", 1, 100, _, a))]).
seq(5834, [all(code_type(a, alnum))]).
seq(5835, [all(sub_atom('a,b,,c', _, 3, 3, ""))]).
seq(5836, [all(sub_atom([32,98,46,97,46,32,97], -1, -1, _, '1.b'))]).
seq(5837, [atom_to_term('/* c', T, B)]).
seq(5838, [number_string(N, "")]).
seq(5839, [all(string_concat(X, Y, '\x9\1'))]).
seq(5840, [all(char_type('\xfb00\', lower(U)))]).
seq(5841, [all(sub_string("", 5, 100, 100, _))]).
seq(5842, [all(sub_string('X_1', -1, 5, 0, ""))]).
seq(5843, [format_atom_('~`-t~8||', [write(z)], A)]).
seq(5844, [all(code_type('\xaa\', space))]).
seq(5845, [all(code_type(55295, white))]).
seq(5846, [all(sub_atom('1\x3c2\', B, L, A, ".\x9\"))]).
seq(5847, [all(string_code(0, ' .\xff\++', C))]).
seq(5848, [all(char_type('\x23c7a\', graph))]).
seq(5849, [all(sub_string([1114112], B, L, A, a))]).
seq(5850, [all(code_type(962, period))]).
seq(5851, [term_string(T, '_G1+_')]).
seq(5852, [all(string_concat([1114112], "\xe9\\\\x2160\_0\xff21\", Z))]).
seq(5853, [all(code_type(90, thousands_sep))]).
seq(5854, [all(string_concat(X, '.A\'', []))]).
seq(5855, [collation_key("Z0", K)]).
seq(5856, [all(sub_string('.\'\'', 2, 100, 1, a))]).
seq(5857, [compare(O, '\xa\ Z\\', 'abc')]).
seq(5858, [collation_key(123, K)]).
seq(5859, [all(string_concat('Z', Y, '-\xdf\\x1c5\'))]).
seq(5860, [atom_to_term('"str" - 0''a', T, B)]).
seq(5861, [all(text_concat([1114112], "0x1A", [-1]))]).
seq(5862, [downcase_atom('Z_ ', _)]).
seq(5863, [string_length('a.b.c', _)]).
seq(5864, [format_atom_('~t~a~t~11+|', [1,a], A)]).
seq(5865, [all(code_type(978, paren(C)))]).
seq(5866, [term_string(f('$VAR'(3), "f(X, \"y\")", - 1, -(1), [a|T]), A)]).
seq(5867, [all(char_type('\x35b8\', end_of_line))]).
seq(5868, [all(text_concat(X, Y, []))]).
seq(5869, [string_length('f(X, "y")', _)]).
seq(5870, [all(sub_atom('\xa\ ', 2, 0, 3, a))]).
seq(5871, [atomic_list_concat([_,a,a], '', R)]).
seq(5872, [term_to_atom(f(X, 'A', 'f(X, "y")', "b c", Y, X), A)]).
seq(5873, [atomic_list_concat(L, '1\'', 1.0e10)]).
seq(5874, [all(string_code(0, '\x660\.\x212a\,\xc9\\x2160\', C))]).
seq(5875, [all(sub_atom("\x660\", B, L, A, "1 "))]).
seq(5876, [all(atom_concat("  \x9\", 'abc', Z))]).
seq(5877, [atomic_list_concat([], -, R)]).
seq(5878, [all(sub_atom('_ _.a a', B, L, A, 1))]).
seq(5879, [collation_key('\xe9\1-', K)]).
seq(5880, [read_term_from_atom('0x1A', T, _)]).
seq(5881, [all(code_type(37925, alpha))]).
seq(5882, [term_to_atom(T, "hello world")]).
seq(5883, [term_string(T, "\xa\\x1f600\ \x660\\x0\")]).
seq(5884, [all(code_type(8260, white))]).
seq(5885, [split_string('\xb5\\x3c2\-\x1c5\aZ', "ab", " ", L)]).
seq(5886, [number_codes(N, "1.0Inf")]).
seq(5887, [collation_key('aaa', K)]).
seq(5888, [number_codes(1.0e-10, L)]).
seq(5889, [atom_chars('\x3a3\\'\x9\1', L)]).
seq(5890, [string_chars('', L)]).
seq(5891, [all(text_concat('Z\x130\\xff21\ ', Y, '  pad  '))]).
seq(5892, [term_string(f('$VAR'(3), "", - 1, -(1), [a|T]), A)]).
seq(5893, [format_atom_('~z', [], A)]).
seq(5894, [collation_key("", K)]).
seq(5895, [all(sub_atom('.', B, L, A, '/path/to/x.pl'))]).
seq(5896, [compare(O, ['f','(','X',',',' ','"','y','"',')'], 'f(X, "y")')]).
seq(5897, [all(sub_string('\'q\'', B, L, A, a))]).
seq(5898, [split_string("", "ab", "", L)]).
seq(5899, [compare(O, '\xc9\', 'a,b,,c')]).
seq(5900, [all(atom_concat('\x85\\x17f\\x0\+\'\x3c2\', Y, 'aaa'))]).
seq(5901, [string_lower("\x3a3\1", a)]).
seq(5902, [all(string_concat(['\x2160\','\xc9\',' ','\'',' ','A','\\'], ['0','x','1','A'], ['\'','q','\'']))]).
seq(5903, [atomic_list_concat(L, 1, [' ','a','_','\xa\'])]).
seq(5904, [compare(O, "1", 99999999999999999999)]).
seq(5905, [compare(O, [88,95,49], 'b\x9\Z\x9\')]).
seq(5906, [all(text_concat('0x1A', Y, ''))]).
seq(5907, [term_to_atom(N, '3 foo')]).
seq(5908, [atomic_list_concat(L, ab, [1114112])]).
seq(5909, [atom_chars('a ', L)]).
seq(5910, [name(N, "-12.5e3")]).
seq(5911, [all(text_concat(1r3, f(a), [46]))]).
seq(5912, [all(code_type(45787, end_of_line))]).
seq(5913, [all(code_type(158688, newline))]).
seq(5914, [all(sub_string(['f','(','X',',',' ','"','y','"',')'], 0, 2, 1, '-'))]).
seq(5915, [string_lower("abc", a)]).
seq(5916, [all(sub_string('\xa\A ', 2, 3, 100, ''))]).
seq(5917, [atomic_list_concat(L, _, 1.5)]).
seq(5918, [atom_length('a.b.c', _)]).
seq(5919, [all(sub_string('a.b.c', 1, 1, 2, _))]).
seq(5920, [number_codes(N, "-1.5NaN")]).
seq(5921, [string_length("_ 0 ", _)]).
seq(5922, [all(sub_atom([], -1, 100, 3, _))]).
seq(5923, [all(atom_concat([48,65,65,65,10,95,65], 'A_b\xa\\xa\', 'aaa'))]).
seq(5924, [all(sub_atom("0x1A", -1, _, 2, _))]).
seq(5925, [format_atom_('~t~a~t~11+|', [_], A)]).
seq(5926, [all(sub_string([39,113,39], 5, 1, 5, 1))]).
seq(5927, [term_string(f('$VAR'(3), [a|_], - 1, -(1), [a|T]), A)]).
seq(5928, [term_string(T, "\x130\\xdf\", [variable_names(V)])]).
seq(5929, [all(sub_string("abc", B, L, A, '\'q\''))]).
seq(5930, [split_string('b\x9\\xa\1', "0x1A", "\x85\\x9\", L)]).
seq(5931, [atomic_list_concat([1,a,1], '\xe9\\\', R)]).
seq(5932, [compare(O, '\xe9\\xff21\+\\', [97,98,97,98])]).
seq(5933, [term_string(T, '_G1+_', [variable_names(V)])]).
seq(5934, [string_codes(S, ['a','b','c'])]).
seq(5935, [all(char_type('\x142d5\', code(K)))]).
seq(5936, [number_string(N, "0'a")]).
seq(5937, [collation_key('', K)]).
seq(5938, [format_atom_('~i~a', [[quoted(true)]], A)]).
seq(5939, [all(char_type('\x2028\', ascii))]).
seq(5940, [all(sub_string('[]', -1, 100, 100, a))]).
seq(5941, [string_lower('/path/to/x.pl', abc)]).
seq(5942, [atomic_list_concat(L, _, '\\  \\')]).
seq(5943, [term_string(f('$VAR'(3), '', - 1, -(1), [a|T]), A)]).
seq(5944, [all(sub_atom('\xc9\\xa0\b\xfb01\\x2160\\x9\', -1, -1, 2, _))]).
seq(5945, [all(sub_string([32], 100, -1, -1, a))]).
seq(5946, [atom_chars('\\.b0', L)]).
seq(5947, [all(code_type(129005, csymf))]).
seq(5948, [split_string("", "ab", " ", L)]).
seq(5949, [all(atom_concat(X, '\x130\\xfb01\', "\x2160\_\x3c2\A"))]).
seq(5950, [all(char_type('\x370\', code(K)))]).
seq(5951, [all(code_type(123, code(K)))]).
seq(5952, [compare(O, '', 'X_1')]).
seq(5953, [split_string(" \x9\0", "/", "", L)]).
seq(5954, [split_string([223,32,39,65,9,383], "f(X, \"y\")", " ", L)]).
seq(5955, [string(1r3)]).
seq(5956, [all(atom_concat(X, Y, [39,113,39]))]).
seq(5957, [all(string_concat(1r3, f(a), "\x2160\"))]).
seq(5958, [all(code_type('\xb7\', paren(C)))]).
seq(5959, [all(sub_atom('bAab\xa\\xa\', 3, 0, 3, 'abab'))]).
seq(5960, [term_to_atom(T, '/* c')]).
seq(5961, [all(sub_string('  ', 100, 100, -1, 'abab'))]).
seq(5962, [all(string_concat(X, Y, Z))]).
seq(5963, [atom_to_term('[1,2|T]', T, B)]).
seq(5964, [all(char_type('\xff21\', period))]).
seq(5965, [all(char_type('\xa640\', decimal_point))]).
seq(5966, [all(code_type(96, decimal_point))]).
seq(5967, [all(sub_atom('\x2160\\xfb01\\x0\_', 0, 1, -1, 'a,b,,c'))]).
seq(5968, [all(sub_string("0x1A", 100, 5, 100, '-'))]).
seq(5969, [name('.', L)]).
seq(5970, [format_atom_('~z', [], A)]).
seq(5971, [atomic_list_concat(["\x9\\x3a3\-\xb5\\x1f600\\x2160\",a], R)]).
seq(5972, [all(sub_string('', -1, _, 0, 1))]).
seq(5973, [format_atom_('~t~w~10||', [_,[104,105],'A b'], A)]).
seq(5974, [upcase_atom(['a','a','a'], abc)]).
seq(5975, [split_string('_0Z\xff21\a\xe9\\x4e2d\', ".\\ ", " ", L)]).
seq(5976, [all(code_type(65535, end_of_line))]).
seq(5977, [format_atom_('~t~w~10||', [3.5], A)]).
seq(5978, [all(char_type(ab, print))]).
seq(5979, [all(text_concat("\xff21\\xb5\", '\x130\+', Z))]).
seq(5980, [term_string(T, '/* c')]).
seq(5981, [all(code_type(8486, white))]).
seq(5982, [all(char_type('\x2f114\', lower(U)))]).
seq(5983, [atom_length('Z1a\xc9\Z', a)]).
seq(5984, [all(sub_atom(' 1b', _, 0, 2, 1))]).
seq(5985, [split_string('A .\x9\_', "ab", "", L)]).
seq(5986, [all(char_type('\x24fce\', punct))]).
seq(5987, [atomic_list_concat([], R)]).
seq(5988, [all(sub_atom([128512,133], 5, 2, -1, "\x9\b"))]).
seq(5989, [split_string([1,a], _, " ", L)]).
seq(5990, [term_to_atom(N, '1.0Inf')]).
seq(5991, [atomic_list_concat([f(x),f(x),a,'  pad  '], 'ab', R)]).
seq(5992, [all(char_type('\xff\', code(K)))]).
seq(5993, [split_string('/path/to/x.pl', ".", "", L)]).
seq(5994, [atom_codes(1r3, L)]).
seq(5995, [all(char_type('\xe1f5\', end_of_line))]).
seq(5996, [string_length("/path/to/x.pl", _)]).
seq(5997, [all(sub_atom(' A\xb5\\x9\\xc9\', -1, 2, -1, 1))]).
seq(5998, [atomic_list_concat([1,_,a], '\\', R)]).
seq(5999, [number_string(N, "+12")]).
seq(6000, [atomic_list_concat(L, ',', '0\\  \x9\\\')]).
