// Feste Stellen im Plugin VIronMan.asi 0.3.2. Fuer eine neue Fassung: ~/gta6/werkzeuge/plugin-abgleich/abgleich.py ALT NEU ADRESSEN
#pragma once
#define PLUGIN_FASSUNG "0.3.2"
#define PLUGIN_GROESSE 36573696
#define PLUGIN_TLS 76
#define A_HAKEN        0x1b8d00  // 0.3.1: 0x109830
#define A_SCHREIBEN    0xe98c0   // 0.3.1: 0xd1040
#define A_INIT         0xea950   // 0.3.1: 0xd1a80
#define A_TAKT         0x97970   // 0.3.1: 0x875e0
#define A_RAD          0x434064  // 0.3.1: 0x3d6e74
#define A_MAUS         0xbbb20   // 0.3.1: 0xa6d40
#define A_MAUSSUMME    0x434078  // 0.3.1: 0x3d6e88
#define A_REAKTOR      0x404ca3  // 0.3.1: 0x3ab583
#define A_ANZUG        0x404ca4  // 0.3.1: 0x3ab584
#define A_UEBERGANG    0x404ca8  // 0.3.1: 0x3ab588
#define A_FIGUR        0x450050  // 0.3.1: 0x3eaf30
#define A_ANZUGTASTE   0xd4e40   // 0.3.1: 0xbea10
#define A_ANZUGRUF     0xd5346   // 0.3.1: 0xbef16
#define A_HUDAUS       0x2ac9d4  // 0.3.1: 0x25dcfc
#define A_HUDSCHLOSS   0x2ac9f8  // 0.3.1: 0x25dd20
#define A_HUDKETTE     0x2ac9c0  // 0.3.1: 0x25dce8
#define A_HUDWARTEN    0x42bdf0  // 0.3.1: 0x3cec08
#define A_HUDBEREIT    0x2547e0  // 0.3.1: 0x211778
#define A_HUDZEICHNEN  0xa86d0   // 0.3.1: 0x95990
#define T_BLATT        0x123300  // 0.3.1: 0x108300
#define T_LESEN        0x1ae30   // 0.3.1: 0x166f0
#define T_TEXTENDE     0x124000  // 0.3.1: 0x109000
#define T_G1           0x33ee70  // 0.3.1: 0x2e84b4
#define T_G5           0x346094  // 0.3.1: 0x2ef6d8
#define T_G6           0x346090  // 0.3.1: 0x2ef6d4
#define T_G7           0x336d04  // 0.3.1: 0x2e5204
#define T_FLUG         0x44c568  // 0.3.1: 0x3e8148
#define T_HUDDATEN     0x255428  // 0.3.1: 0x2123a8
#define T_UHR          0x4ae20   // 0.3.1: 0x414f0
#define T_G8           0x3453b0  // 0.3.1: 0x2ee9f4
// Ring der Anzugbilder (8 zu 0xd00): +0x1dc Kamera des Spiels mit Kantenversatz bei +0x21c, +0x22c das Bild, +0xed8 gueltig
#define T_RING         0x336b30
#define T_RINGNR       0x33d50c
// Umleitungen, die das Plugin selbst setzt: beim Anziehen oder wenn schon jemand an der Stelle sitzt (0x80526 neu in 0.3.2)
#define A_UMLEITEN     0x59120   // 0.3.1: 0x4d220
#define A_UMLEITRUFE {0x79b0e,0x80526,0xa09c4,0xa0b83,0xa0d19,0xdb927,0xdbad0}
#define A_SPAET        0x79960   // 0.3.1: 0x6c090
#define A_HELM         0x404de0  // 0.3.1: 0x3ab6c0
#define A_HELMBILD     0x3460a4  // 0.3.1: 0x2ef6e8
#define PORTFASSUNG "2.2.0-pengvin.1"
