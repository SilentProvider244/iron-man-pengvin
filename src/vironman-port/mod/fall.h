// Ruhiger Fall ohne Fallschirm, solange der Arc-Reaktor auf der Brust sitzt oder der Anzug an ist.
// Das Spiel schaltet ab einer Fallhoehe je Figur (Vorgabe 15 m, game+0x4b0fadd) auf die zappelnde Puppe um. Der Wert -1 heisst dort "nie",
// 15 heisst "Vorgabe des Spiels". Gesetzt wird er vor dem Sprung, denn wenn die Puppe erst laeuft, ist es zu spaet.
static int fnat(u64 h,vise_native_ctx_v1*x,u64 p0,u64 p1,int n){x->size=sizeof*x;x->arg_count=n;x->args[0]=p0;x->args[1]=p1;return !vnat0(V->ctx,h,x);}
static int fja(u64 h,u64 p0,u64 p1,int leer){vise_native_ctx_v1 x={0};return fnat(h,&x,p0,p1,2)&&x.return_count?(int)x.returns[0]:leer;}
static void fschwelle(u64 p0,u64 p1,float v){vise_native_ctx_v1 x={0};memcpy(&x.args[2],&v,4);fnat(0x904a2993ea9f3327,&x,p0,p1,3);}
static int inluft;
static void fall_takt(u8*b,int an){
 static u64 f0,f1;static int gesetzt,haltung,z;static double naechst;
 vise_native_ctx_v1 x={sizeof x};if(vnat0(V->ctx,0x6471f11ff69d8a77,&x)||x.return_count<2||!(x.returns[0]|x.returns[1])){gesetzt=haltung=inluft=0;return;}
 u64 p0=x.returns[0],p1=x.returns[1];int anzug=b[A_ANZUG]||*(int*)(b+A_UEBERGANG);inluft=fja(0xb68dff497791c813,p0,p1,0);
 if(gesetzt&&(p0!=f0||p1!=f1)){fschwelle(f0,f1,15);gesetzt=0;} // andere Figur: die alte faellt wieder wie immer
 int soll=an&&(b[A_REAKTOR]||anzug||(gesetzt&&inluft));
 if(!soll){if(gesetzt){fschwelle(p0,p1,15);gesetzt=0;}haltung=0;return;}
 double j=jetztS();if(!gesetzt||j>naechst){naechst=j+0.5;fschwelle(p0,p1,-1);f0=p0;f1=p1;if(!gesetzt&&z++<3)say("Ruhiger Fall: Panikfall des Spiels aus");gesetzt=1;}
 // Haltung wie beim Fallschirmsprung, nur bei tiefen Stuerzen und solange das Plugin nicht selbst fliegt
 if(anzug||!inluft){haltung=0;return;}if(haltung||!fja(0x0e3b205c046d5efd,p0,p1,0)||fja(0xf0e3edff82317425,p0,p1,1)||fja(0xa7e3a4aab81b1688,p0,p1,1)||fja(0x833686498630267d,p0,p1,0)>=0)return;
 vise_native_ctx_v1 h={0},v={0};h.args[2]=1;if(!fnat(0x5f709c16f2c4a451,&h,p0,p1,3)||!h.return_count||!fnat(0x27306b56b7fa2d4e,&v,p0,p1,3)||v.return_count<2)return;
 float hoch,vz;memcpy(&hoch,&h.returns[0],4);memcpy(&vz,&v.returns[1],4);if(hoch<25||vz>-6)return;
 vise_native_ctx_v1 s={0};fnat(0x1ac94f5f9fe8c930,&s,p0,p1,2);haltung=1;static int y;if(y++<5)say("Ruhiger Fall: Haltung wie im freien Fall (Hoehe %.0f m, %.0f m/s)",hoch,vz);}
