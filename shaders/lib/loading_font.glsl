// Made by tools/abertura_fonte.py: the letters of the opening screen, 5 x 7 (our own), and its words. Each glyph is two numbers: its rows
// 0 to 3 and 4 to 6, five bits each, the left pixel the highest.
const uvec2 LOAD_FONT[40] = uvec2[](
    uvec2(1033774u, 17969u), uvec2(1001022u, 31281u), uvec2(541230u, 14896u), uvec2(575068u, 29265u), uvec2(999967u, 32272u), uvec2(999967u, 16912u),
    uvec2(770606u, 15921u), uvec2(1033777u, 17969u), uvec2(135310u, 14468u), uvec2(807505u, 18004u), uvec2(541200u, 32272u), uvec2(710513u, 17969u),
    uvec2(644913u, 17969u), uvec2(575022u, 14897u), uvec2(1001022u, 16912u), uvec2(1001022u, 18004u), uvec2(475663u, 30753u), uvec2(135327u, 4228u),
    uvec2(575025u, 14897u), uvec2(575025u, 4433u), uvec2(706097u, 18293u), uvec2(141873u, 4228u), uvec2(133183u, 32264u), uvec2(708142u, 14905u),
    uvec2(135556u, 14468u), uvec2(198190u, 32264u), uvec2(198190u, 14881u), uvec2(600258u, 2143u), uvec2(64031u, 14881u), uvec2(999686u, 14897u),
    uvec2(133183u, 8456u), uvec2(476718u, 14897u), uvec2(509486u, 12353u), uvec2(0u, 0u), uvec2(0u, 12672u), uvec2(133185u, 16648u),
    uvec2(133977u, 19816u), uvec2(1020032u, 132u), uvec2(574464u, 4433u), uvec2(591904u, 276u));
const int LOAD_EACUTE = 40;
const int LOAD_TEXT[175] = int[](
    0, 10, 19, 13, 15, 0, 3, 0, 33, 37, 33, 8, 0, 16, 7, 0, 3, 4, 15, 16, 33, 2, 13, 11,
    14, 8, 10, 4, 3, 16, 7, 0, 3, 4, 15, 16, 33, 2, 13, 11, 14, 8, 10, 0, 3, 13, 16, 16,
    9, 21, 33, 0, 12, 3, 33, 0, 8, 15, 2, 40, 18, 33, 4, 33, 0, 17, 11, 13, 16, 5, 4, 15,
    0, 10, 8, 6, 7, 17, 16, 10, 18, 22, 4, 16, 1, 10, 13, 2, 9, 33, 15, 4, 10, 8, 4, 5,
    15, 4, 10, 4, 19, 13, 33, 3, 13, 16, 33, 1, 10, 13, 2, 13, 16, 12, 4, 18, 15, 0, 10, 33,
    12, 4, 17, 20, 13, 15, 9, 33, 15, 4, 3, 4, 33, 12, 4, 18, 15, 0, 10, 33, 13, 9, 24, 34,
    26, 33, 0, 24, 34, 26, 33, 1, 24, 34, 25, 33, 0, 24, 34, 25, 33, 1, 24, 34, 24, 33, 0, 24,
    34, 24, 33, 1, 24, 34, 23);
// (where each word begins and how long it is: ivec2(from, length); two of them where English and Portuguese differ)
const ivec2 LOAD_TITLE = ivec2(0, 8);
const ivec2 LOAD_IA = ivec2(8, 5);
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_COMPILED = ivec2(29, 18);
#else
const ivec2 LOAD_COMPILED = ivec2(13, 16);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_SKY = ivec2(58, 15);
#else
const ivec2 LOAD_SKY = ivec2(47, 11);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_LIGHT = ivec2(79, 5);
#else
const ivec2 LOAD_LIGHT = ivec2(73, 6);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_TILES = ivec2(96, 17);
#else
const ivec2 LOAD_TILES = ivec2(84, 12);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_NET = ivec2(128, 12);
#else
const ivec2 LOAD_NET = ivec2(113, 15);
#endif
const ivec2 LOAD_OK = ivec2(140, 2);
const ivec2 LOAD_M130 = ivec2(142, 5);
const ivec2 LOAD_M131 = ivec2(147, 5);
const ivec2 LOAD_M120 = ivec2(152, 5);
const ivec2 LOAD_M121 = ivec2(157, 5);
const ivec2 LOAD_M110 = ivec2(162, 5);
const ivec2 LOAD_M111 = ivec2(167, 5);
const ivec2 LOAD_M100 = ivec2(172, 3);
const int LOAD_DIGIT_0 = 23, LOAD_SLASH = 35, LOAD_PERCENT = 36, LOAD_V = 38, LOAD_DOT = 34, LOAD_TICK = 39;
