// Weiterer Blick im Flug: Die Verfolgerkamera des Spiels (Tabelle game+0x65b61b0, Funktion +0xfbcc20) legt ihr Sichtfeld zuletzt in cam+0x70 (Grad) ab.
// Die Mod haengt sich dahinter und gibt weich etwas dazu. Steht dort schon eine andere Mod, wird sie weiter aufgerufen.
static u64*kplatz,kecht;static volatile float kdazu;static pengvin_config_id_t kcfg;static int kda;
static W u64 kam_mit(u8*cam){u64 r=((W u64(*)(void*))kecht)(cam);float d=kdazu,*f=(float*)(cam+0x70);if(d>0.01f&&*f>10&&*f<100)*f=*f+d>110?110:*f+d;return r;}
static void kam_an(void){static int ver;if(kplatz||ver)return;ver=1;static const u8 soll[5]={0xc5,0xfa,0x11,0x46,0x70};if(memcmp((void*)(GAME+0xfbced2),soll,5)){say("Kamera des Spiels sieht anders aus, Blick bleibt wie er ist");return;}
 kplatz=(u64*)(GAME+0x65b61b0);kecht=*kplatz;u64 n=(u64)kam_mit;if(!kecht||!schreiben(kplatz,&n,8)){kplatz=0;return;}say("Weiterer Blick im Flug verbunden%s",kecht==GAME+0xfbcc20?"":" (hinter einer anderen Mod)");}
static void kam_aus(void){if(kplatz&&*kplatz==(u64)kam_mit)schreiben(kplatz,&kecht,8);}
static void kam_takt(u8*b,double dt){static float ist;static double luft;float soll=0;int g=kda?(int)H->config.get_int(H->config.ctx,kcfg):0;
 if(g>0&&b[0x3955d4]){kam_an();luft=inluft?luft+dt:0;if(luft>0.35)soll=g;}else luft=0;
 double k=dt*2.5;if(k>1)k=1;ist+=(soll-ist)*k;if(soll==0&&ist<0.02f)ist=0;kdazu=ist;}
