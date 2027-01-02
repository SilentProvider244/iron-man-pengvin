// VIronMan unter PengVIn: laedt das unveraenderte Windows-Plugin in PengVIns nahen Speicher und reicht Windows, VISE und Direct3D 12 nach.
#define _GNU_SOURCE
#define ALS_MOD 1
#include "pengvin_mod.h"
#include "../lader/lader.c"
#include <dlfcn.h>
#include "vise.h"
#include "../lader/anzeige.h"
static const pengvin_host_api_t*H; static char mdir[512],mid[64]; static u8 tasten[256]; static volatile int stand; // 0 wartet, 1 laeuft, -1 aus
static void say(const char*f,...){static int n;if(n>4000)return;n++;char b[2048];va_list a;va_start(a,f);int k=vsnprintf(b,sizeof b,f,a);va_end(a);if(k>2047)k=2047;while(k&&b[k-1]=='\n')k--;if(k>0)H->log(H->ctx,2,(pengvin_utf8_t){(void*)b,k});}
// ---- Thread-Speicher des Plugins: jeder Thread bekommt beim ersten Zugriff seinen eigenen Block

// Endet ein Faden, gibt pthread seinen Speicher hier frei. Die Bibliothek bleibt dafuer geladen, siehe tlsstart
static pthread_key_t tlsweg;static int tlswegda;static void tlsfrei(void*p){u64*a=p;meinTls=0;free((void*)a[0]);free(a);}
__attribute__((constructor)) static void tlsstart(void){Dl_info d;if(dladdr((void*)tlsfrei,&d)&&dlopen(d.dli_fname,RTLD_NOW|RTLD_NODELETE))tlswegda=!pthread_key_create(&tlsweg,tlsfrei);}
__attribute__((used,visibility("hidden"))) W u64*tls_holen(void){if(!meinTls){u8*d=calloc(1,tlslen+tlszero+64);u64*a=calloc(64,8);if(!d||!a)abort();memcpy(d,tlsraw,tlslen);a[0]=(u64)d;meinTls=a;if(tlswegda)pthread_setspecific(tlsweg,a);}return meinTls;}
#define TLSSTUB(name,vor,nach) __asm__(".text\n.hidden " name "\n.globl " name "\n" name ":\npushfq\npush %rax\npush %rcx\npush %rdx\npush %r8\npush %r9\npush %r10\npush %r11\npush %rbp\nmov %rsp,%rbp\nsub $144,%rsp\nand $-16,%rsp\n" \
 "movups %xmm0,32(%rsp)\nmovups %xmm1,48(%rsp)\nmovups %xmm2,64(%rsp)\nmovups %xmm3,80(%rsp)\nmovups %xmm4,96(%rsp)\nmovups %xmm5,112(%rsp)\ncall tls_holen\n" \
 "movups 32(%rsp),%xmm0\nmovups 48(%rsp),%xmm1\nmovups 64(%rsp),%xmm2\nmovups 80(%rsp),%xmm3\nmovups 96(%rsp),%xmm4\nmovups 112(%rsp),%xmm5\n" \
 "mov %rbp,%rsp\n" vor "pop %rbp\npop %r11\npop %r10\npop %r9\npop %r8\npop %rdx\npop %rcx\npop %rax\npopfq\nret\n");extern char nach[];
TLSSTUB("tls_rax","mov %rax,56(%rsp)\n",tls_rax) TLSSTUB("tls_rdx","mov %rax,40(%rsp)\n",tls_rdx) TLSSTUB("tls_r11","mov %rax,8(%rsp)\n",tls_r11) TLSSTUB("tls_rsi","mov %rax,%rsi\n",tls_rsi) TLSSTUB("tls_r12","mov %rax,%r12\n",tls_r12)
#include "schrift.h"
// ---- Windows-Funktionen, die PengVIn selbst hat
static W void*(*pvLoad)(const u16*,void*,u32);static W void*(*pvProc)(void*,const char*);static void*pvKern;
static void* spielimport(const char*n){u8*b=(u8*)GAME,*pe=b+rd32(b+60);u8*d=b+rd32(pe+24+112+8);for(;rd32(d+12);d+=20){u32 i=rd32(d)?rd32(d):rd32(d+16);u64*in=(u64*)(b+i),*out=(u64*)(b+rd32(d+16));for(;*in;in++,out++)if(!(*in>>63)&&!strcmp((char*)b+*in+2,n))return (void*)*out;}return 0;}
static const char*vonPv[]={"RtlUnwindEx","RtlUnwind","RtlVirtualUnwind","RtlLookupFunctionEntry","RtlCaptureContext","RtlPcToFileHeader","RaiseException","CreateThread","OpenThread","SuspendThread","ResumeThread","GetThreadContext","SetThreadContext","SetThreadPriority","CreateToolhelp32Snapshot","Thread32First","Thread32Next","CreateEventW","SetEvent","WaitForSingleObject","GetCurrentThread","GetCurrentThreadId","GetCurrentProcess","GetCurrentProcessId","CoInitializeEx","CoUninitialize",0};
#define XPAD ((void*)0x3333)
static W u32 padM(u32 n,u8*o);static W int(*pvClose)(void*);static W int closeM(void*h){u64 v=(u64)h;if(v>=FH&&v<FH+0x10000)return Close_(h);return pvClose?pvClose(h):1;}
static W void* loadM(const u16*n){char a[300];w2a(n,a,300);if(strcasestr(a,"xinput1_4"))return XPAD;void*h=strcasestr(a,"xaudio2_9")?pvLoad(n,0,0):0;say("LoadLibrary %s: %s",a,h?"PengVIn":"nein");if(!h)lasterr=126;return h;}
static W void* loadExM(const u16*n,void*f,u32 g){return loadM(n);}
static void* procsuche(void*m,const char*n){if(m==XPAD)return (u64)n>65535&&!strcmp(n,"XInputGetState")?padM:0;if((u64)m==FAKE)return strcmp(n,"ffxDispatch")?0:ffx_fn;if(m==(void*)0x1111||m==(void*)0x2222||!m||m==(void*)GAME||m==base)return lookup(n);void*p=pvProc(m,n);say("GetProcAddress %.60s: %s",(u64)n>65535?n:"#",p?"ja":"nein");return p;}
static W void* procM(void*m,const char*n){void*p=procsuche(m,n);if(!p)lasterr=127;return p;}
static W void* vallocM(void*a,u64 n,u32 t,u32 p){if((p&0xf0)&&n<=1<<20)return (void*)H->code.near_alloc(H->code.ctx,n,0x40);return VirtualAlloc_(a?0:a,n,t,p);}
static W int vprotM(void*a,u64 n,u32 p,u32*o){u64 x=(u64)a;if(o)*o=0x20;static W int(*vp)(void*,u64,u32,u32*);if(!vp)vp=pvProc(pvKern,"VirtualProtect");if(x>=(u64)base&&x<(u64)base+imgsize)return 1;if(x>=FAKE&&x<FAKE+65536)return 1;return vp?vp(a,n,p,o):0;}
static W int schreiben(void*at,const void*von,u32 n){pengvin_code_patch_t p={sizeof p,n,(u64)at,0,von,0};u32 r=H->code.patch_paused(H->code.ctx,&p,1,200);if(r)say("Spielstelle +%lx nicht geschrieben (%u)",(u64)at-GAME,r);return r==0;}
#ifdef TESTLAUF
static int tl_taste(int vk);
#else
#define tl_taste(v) 0
#endif
static W int keyM(int vk){vk&=255;if(tl_taste(vk))return 0x8000;if(vk<7)return tasten[vk]?0x8000:0;if(vk>=0x10&&vk<=0x12){int l=0xa0+2*(vk-0x10);if(H->input.is_key_down(l)||H->input.is_key_down(l+1))return 0x8000;}return H->input.is_key_down(vk)?0x8000:0;}
// Controller: das Plugin fragt XInput, PengVIn hat denselben Stand
static short xs(float f){f=f>1?1:f<-1?-1:f;return f*32767;}
static W u32 padM(u32 n,u8*o){pengvin_pad_t p={0};if(n>3||!o||!H->input.pad_state||!H->input.pad_state(n,&p))return 1167;static const u16 x[14]={0x10,0x20,0x1000,0x2000,0x4000,0x8000,1,2,4,8,0x100,0x200,0x40,0x80};u16 b=0;for(int i=0;i<14;i++)if(p.buttons>>i&1)b|=x[i];
 static volatile u32 nr[4];u8 g[12];memcpy(g,&b,2);float l=p.left_trigger,r=p.right_trigger;g[2]=(l<0?0:l>1?1:l)*255;g[3]=(r<0?0:r>1?1:r)*255;short s[4]={xs(p.left_x),xs(p.left_y),xs(p.right_x),xs(p.right_y)};memcpy(g+4,s,8);u32 k=__atomic_add_fetch(&nr[n],1,5);memcpy(o,&k,4);memcpy(o+4,g,12);return 0;}
static W int vkscan(char c){return c>='a'&&c<='z'?c-32:(c>='A'&&c<='Z')||(c>='0'&&c<='9')?c:-1;}
#ifndef TESTLAUF
#define TFOKUS 0
#else
#define TFOKUS 1
#endif
static W void* fgM(void){return TFOKUS||H->input.window_focused()?(void*)0x5555:0;}
static W u32 wtpM(void*w,u32*p){static W u32(*id)(void);if(!id)id=pvProc(pvKern,"GetCurrentProcessId");if(p)*p=id?id():getpid();return 1;}
static W void exitM(u32 c){say("ExitProcess %u, Thread angehalten",c);for(;;)pause();}
static W u32 sysdir(u16*o,u32 n){static const char*s="Z:\\windows";u32 i=0;for(;s[i]&&i+1<n;i++)o[i]=s[i];o[i]=0;return i;}
// Seit 0.3.1: CoCreateInstance sucht nur dann andere Tongeraete, wenn das normale nicht aufgeht. Ein Nein faengt das Plugin ab. Umgebungswerte (HDR-Helligkeit) gibt es hier nicht.
static W int comM(void*a,void*b,u32 c,void*d,void**o){if(o)*o=0;return (int)0x80040154;} static W void comfrei(void*p){} static W u32 envM(const char*n,char*o,u32 c){if(o&&c)*o=0;return 0;}
#include "sprache.h"
static struct{const char*n;void*f;}eigen[]={{"MultiByteToWideChar",mb2w},{"WideCharToMultiByte",w2mb},{"NormalizeString",normal},{"CreateFileW",dauf},{"GetFileAttributesExW",dattr},{"GetFileSize",dgross},{"CreateDirectoryW",dordner},{"FindFirstFileW",derste},{"FindNextFileW",dnaechste},{"FindClose",dzu},{"GetUserDefaultUILanguage",uisprache},{"LCIDToLocaleName",lcname},{"TrySubmitThreadpoolCallback",tpool},{"GetSystemWindowsDirectoryW",sysdir},{"K32GetModuleInformation",modinfo},
 {"EnumFontFamiliesExW",gdiEnum},{"GetGlyphIndicesW",gdiNr},{"ScriptItemize",unein},{"ScriptGetFontProperties",unein},{"ScriptLayout",unein},{"ScriptShape",unein},{"ScriptPlace",unein},{"ScriptFreeCache",unfrei},
 {"CoCreateInstance",comM},{"CoTaskMemFree",comfrei},{"GetEnvironmentVariableA",envM},{"CloseHandle",closeM},{"LoadLibraryW",loadM},{"LoadLibraryExW",loadExM},{"GetProcAddress",procM},{"VirtualAlloc",vallocM},{"VirtualProtect",vprotM},{"GetAsyncKeyState",keyM},{"VkKeyScanA",vkscan},{"GetForegroundWindow",fgM},{"GetWindowThreadProcessId",wtpM},{"ExitProcess",exitM},{"GetSystemDirectoryW",sysdir},{"CreateCompatibleDC",gdiDC},{"CreateFontW",gdiFont},{"SelectObject",gdiSel},{"GetTextFaceW",gdiName},{"GetGlyphOutlineW",gdiGlyph},{"DeleteObject",gdiEins},{"DeleteDC",gdiDCweg},{"GetStockObject",gdiStock}};
#include "../../gemeinsam/seh.h"
static void* pvhol(const char*n){void*p=spielimport(n);return p?p:pvProc(pvKern,n);}
static void* import(const char*n){for(u32 i=0;i<sizeof eigen/sizeof*eigen;i++)if(!strcmp(eigen[i].n,n))return eigen[i].f;for(int i=0;vonPv[i];i++)if(!strcmp(vonPv[i],n)){void*p=spielimport(n);if(!p)p=pvProc(pvKern,n);if(!p)say("PengVIn hat %s nicht",n);if(p&&!strcmp(n,"RtlUnwindEx")){seh_pvunwind=p;return seh_unwindex;}if(p)return p;}return lookup(n);}
// ---- VISE
static const vise_host_api_v1*V; static u64 vreihe;
static void(*vlog0)(void*,int,sv);static int(*vcap0)(void*,sv,int*);static int(*vnat0)(void*,u64,void*);static int(*vifc0)(void*,u32,u32,void*);static int(*vname0)(void*,sv,u64*);
typedef struct{u32 size;u16 maj,min;void*ctx;void*f[9];}host;
static void wagensperre(u8*stub);
static void hilfe_meldung(sv*m);
static W void mlog(void*c,int lv,sv*m){hilfe_meldung(m);if(m->n>=18&&memmem(m->p,m->n,"hud: not available",18)){hudda=1;return;}vlog0(V->ctx,lv,*m);}
static W void(*tick)(void*,double);static void*tuser;
static W int mreg(void*c,void*fn,void*u,u64*h){tuser=u;tick=fn;*h=1;return 0;} static W int mgut(void*c,u64 h){return 0;} static W int mno(void){return 3;}
static W int mcap(void*c,sv*n,int*o){return vcap0(V->ctx,*n,o);}
static W int mnat(void*c,u64 h,void*x){return vnat0(V->ctx,h,x);} static W int mifc(void*c,u32 t,u32 m,void*x){return vifc0(V->ctx,t,m,x);} static W int mname(void*c,sv*n,u64*h){return vname0(V->ctx,*n,h);}
static host mh={0x58,1,10,(void*)7,{mlog,mreg,mgut,mcap,mno,mno,mnat,mifc,mname}};
#include "hilfe.h"
#include "reaktor.h"
#include "fall.h"
#include "kamera.h"
#include "wagen.h"
static pengvin_config_id_t rcfg,fcfg;static int rda,fda;
#define TSTIL 0
#define TNURWAHL
#include "../../gemeinsam/tasten.h"
static taktion ta[]={{"suit","Suit on / off","Anzug an / aus","ToggleSuit","ToggleSuit",0x4e,1<<11|1<<7,1},{"flight","Fly / land","Fliegen / landen","ToggleFlight","ToggleFlight",0x77,1<<10|1<<11,0},{"hud","Helmet display","Helmanzeige","ToggleHUD","ToggleHUD",0x76,0,0}};
static twahl tw[]={{"k_up","Keyboard: up","Tastatur: hoch","FlyUp",0,"Space"},{"k_down","Keyboard: down","Tastatur: runter","FlyDown",0,"Ctrl"},{"k_boost","Keyboard: boost","Tastatur: Schub","Boost",0,"Shift"},{"k_aim","Keyboard: aim","Tastatur: zielen","Aim",0,"RightMouse"},{"k_fire","Keyboard: fire","Tastatur: feuern","Fire",0,"LeftMouse"},{"k_scan","Keyboard: scanner","Tastatur: Scanner","ToggleScanner",0,"MiddleMouse"},
 {"p_up","Controller: up","Controller: hoch","FlyUp",1,"Auto"},{"p_down","Controller: down","Controller: runter","FlyDown",1,"B"},{"p_boost","Controller: boost","Controller: Schub","Boost",1,"Auto"},{"p_aim","Controller: aim","Controller: zielen","Aim",1,"LT"},{"p_fire","Controller: fire","Controller: feuern","Fire",1,"RT"},{"p_scan","Controller: scanner","Controller: Scanner","ToggleScanner",1,"R3"},
 {"k_helm","Keyboard: helmet","Tastatur: Helm","ToggleHelmet",0,"B"},{"p_helm","Controller: helmet","Controller: Helm","ToggleHelmet",1,"RB+L3"}};
static volatile int hzeig;static void hknopf(uintptr_t u,pengvin_config_id_t i){hzeig=1;}
// ---- Stellen, die schon eine andere Mod benutzt: an PengVIns gemeinsame Hakenkette haengen
static void verketten(void){static u64 orig[8] __attribute__((aligned(8)));u8*nah=(u8*)H->code.near_alloc(H->code.ctx,4096,0x40);if(!nah)return;
 static const u8 a1[6]={0x41,0x57,0x41,0x56,0x41,0x55},u1[]={0x41,0x5d,0x41,0x5e,0x41,0x5f},a2[6]={0x56,0x57,0x48,0x83,0xec,0x28},u2[]={0x48,0x83,0xc4,0x28,0x5f,0x5e};
 for(int i=0;i<7;i++){u8*e=base+A_HAKEN+24*i;u64 rva=rq((u64)e);u8*ziel=(u8*)GAME+rva;u32 art=rd32(e+16);if(art==2||art==3)continue;/* setzt es erst beim Anziehen, siehe umleiten */if(rva>0x6000000||!memcmp(ziel,e+8,6))continue;
  const u8*un=!memcmp(e+8,a1,6)?u1:!memcmp(e+8,a2,6)?u2:0;u8 echt[6];if(!un||!H->detours_more.original_bytes(H->detours_more.ctx,(u64)ziel,echt,6)||memcmp(echt,e+8,6)){say("Stelle +%lx ist anders belegt, bleibt aus",rva);continue;}
  u8*t=nah+64*i;memcpy(t,e+8,6);memcpy(t+6,un,6);t[12]=0xff;t[13]=0x25;int d=(int)((nah+2048+8*i)-(t+18));memcpy(t+14,&d,4);
  pengvin_detour_desc_t dd={sizeof dd,0,(u64)ziel,0,0,(u64)t,(uintptr_t*)(nah+2048+8*i)};uint64_t hd=0;u32 r=H->detours.install(H->detours.ctx,&dd,&hd);say("Stelle +%lx geteilt mit einer anderen Mod: %u",rva,r);if(r)continue;u64 neu=(u64)t-GAME;memcpy(e,&neu,8);}}
// ---- Umleitungen des Plugins ueber PengVIns gemeinsame Hakenkette statt an ihr vorbei in den Spielcode
static W int umleiten(void*satz,u64 ziel,u64 haken_,const char**grund,u64*orig){static u8*seite;static int n;static pthread_mutex_t m=PTHREAD_MUTEX_INITIALIZER;pthread_mutex_lock(&m);u32 r=4;
 if(!seite)seite=(u8*)H->code.near_alloc(H->code.ctx,4096,0x40);
 if(seite&&n<64){u8*t=seite+32*n,*zelle=seite+2048+8*n;n++;t[0]=0xff;t[1]=0x25;int d=(int)(zelle-(t+6));memcpy(t+2,&d,4);u64 ta=(u64)t;if(orig)memcpy(orig,&ta,8);
  pengvin_detour_desc_t dd={sizeof dd,0,ziel,0,0,haken_,(uintptr_t*)zelle};uint64_t hd=0;r=H->detours.install(H->detours.ctx,&dd,&hd);}
 pthread_mutex_unlock(&m);say("Umleitung +%lx ueber PengVIn: %u",ziel-GAME,r);if(grund)*grund=r?"PengVIn refused the detour":0;return r==0;}
static int umleitrufe(u8*st){static const u32 ort[]=A_UMLEITRUFE;st[0]=0xff;st[1]=0x25;memset(st+2,0,4);void*f=umleiten;memcpy(st+6,&f,8);
 for(int i=0;i<sizeof ort/4;i++){u8*c=base+ort[i];if(*c!=0xe8||c+5+(int)rd32(c+1)!=base+A_UMLEITEN){say("Umleitungsruf +%x passt nicht",ort[i]);return 0;}}
 for(int i=0;i<sizeof ort/4;i++){u8*c=base+ort[i];int d=(int)(st-(c+5));memcpy(c+1,&d,4);}return 1;}
// ---- Kantenversatz, Bewegungsmassstab und Blickwinkel stehen im echten Aufruf des Bildschaerfers: mitlesen und unveraendert weitergeben
static u64*ffxplatz;static W u32(*ffxecht)(void*,u8*);static u8 echt[0x48];
static W u32 ffx_mit(void*c,u8*h){if(h&&*(u64*)h==0x10001){memcpy(echt,h+0x168,sizeof echt);gfx_echt=echt;memcpy(ffx_kopf,h,sizeof ffx_kopf);ffx_kopfda=1;}u32 r=ffxecht(c,h);gfx_echt=0;return r;}
static u64* spielplatz(const char*n){u8*b=(u8*)GAME,*pe=b+rd32(b+60);u8*d=b+rd32(pe+24+112+8);for(;rd32(d+12);d+=20){u32 i=rd32(d)?rd32(d):rd32(d+16);u64*in=(u64*)(b+i),*out=(u64*)(b+rd32(d+16));for(;*in;in++,out++)if(!(*in>>63)&&!strcmp((char*)b+*in+2,n))return out;}return 0;}
static void haken(void){ffxplatz=spielplatz("ffxDispatch");if(!ffxplatz){say("ffxDispatch im Spiel nicht gefunden, ohne Kantenversatz");return;}ffxecht=(void*)*ffxplatz;void*z=ffx_mit;if(!schreiben(ffxplatz,&z,8))ffxplatz=0;}
static int laden(void){
 pvLoad=spielimport("LoadLibraryExW");pvProc=spielimport("GetProcAddress");if(!pvLoad||!pvProc){say("Spiel ohne LoadLibraryExW/GetProcAddress");return 0;}
 static const u16 k32[]={'k','e','r','n','e','l','3','2','.','d','l','l',0};pvKern=pvLoad(k32,0,0);pvClose=pvProc(pvKern,"CloseHandle");
 char p[700];snprintf(p,700,"%s/VIronMan.asi",mdir);snprintf(plug,512,"Z:%s/VIronMan.asi",mdir);snprintf(EXE_,600,"Z:%s/gta6.exe",mdir);for(char*q=plug;*q;q++)if(*q=='/')*q='\\';for(char*q=EXE_;*q;q++)if(*q=='/')*q='\\';
 int f=open(p,O_RDONLY|O_CLOEXEC);struct stat st;if(f<0||fstat(f,&st)||st.st_size!=PLUGIN_GROESSE){say("VIronMan.asi fehlt oder ist eine andere Fassung");return 0;}raw=mmap(0,st.st_size,PROT_READ,MAP_PRIVATE,f,0);close(f);if(raw==MAP_FAILED)return 0;
 u8*pe=raw+rd32(raw+60);int ns=*(u16*)(pe+6);u8*op=pe+24;imgsize=(rd32(op+56)+4095)&~4095u;base=(u8*)H->code.near_alloc(H->code.ctx,imgsize+4096,0x40);FAKE=H->code.near_alloc(H->code.ctx,65536,0x40);if(!base||!FAKE){say("kein naher Speicher");return 0;}
 memcpy(base,raw,rd32(op+60));u8*s=op+*(u16*)(pe+20);for(int i=0;i<ns;i++,s+=40)memcpy(base+rd32(s+12),raw+rd32(s+20),rd32(s+16)<rd32(s+8)?rd32(s+16):rd32(s+8));
 u8*dd=op+112;u64 alt=rq((u64)op+24);int64_t um=(int64_t)((u64)base-alt);
 for(u8*r=base+rd32(dd+40),*e=r+rd32(dd+44);r<e&&rd32(r+4);r+=rd32(r+4))for(u32 i=8;i<rd32(r+4);i+=2){u16 w=*(u16*)(r+i);if(w>>12==10)*(u64*)(base+rd32(r)+(w&4095))+=um;else if(w>>12){say("unbekannte Verschiebung %d",w>>12);return 0;}}
 rsrva=rd32(dd+16);pdrva=rd32(dd+24);pdn=rd32(dd+28)/12;rs=base+rsrva;stub=mmap(0,65536,7,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
 for(u8*d=base+rd32(dd+8);rd32(d+12);d+=20){u64*in=(u64*)(base+(rd32(d)?rd32(d):rd32(d+16))),*out=(u64*)(base+rd32(d+16));for(;*in;in++,out++){const char*n=(char*)base+(*in&0x7fffffff)+2;void*q=import(n);*out=(u64)(q?q:mkstub(n));}}
 u64*tl=(u64*)(base+rd32(dd+72));tlsraw=(u8*)tl[0];tlslen=tl[1]-tl[0];tlsidx=(u32*)tl[2];tlszero=(u32)tl[4];*tlsidx=0;
 u8*spr=base+imgsize;void*z[16]={0};z[0]=tls_rax;z[2]=tls_rdx;z[6]=tls_rsi;z[11]=tls_r11;z[12]=tls_r12;for(int i=0;i<16;i++)if(z[i]){u8*t=spr+16*i;t[0]=0xff;t[1]=0x25;memset(t+2,0,4);memcpy(t+6,&z[i],8);}
 int nt=0;for(u8*c=base+0x1000,*e=c+rd32(raw+rd32(raw+60)+24+*(u16*)(raw+rd32(raw+60)+20)+8)-9;c<e;c++)if(c[0]==0x65&&(c[1]==0x48||c[1]==0x4c)&&c[2]==0x8b&&(c[3]&0xc7)==4&&c[4]==0x25&&rd32(c+5)==0x58){int g=(c[3]>>3&7)|(c[1]&4?8:0);if(!z[g]){say("Thread-Zugriff ueber Register %d unbekannt",g);return 0;}int d=(int)(spr+16*g-(c+5));c[0]=0xe8;memcpy(c+1,&d,4);static const u8 nop[4]={0x0f,0x1f,0x40,0};memcpy(c+5,nop,4);nt++;}
 if(nt!=PLUGIN_TLS){say("Thread-Zugriffe: %d statt %d",nt,PLUGIN_TLS);return 0;}
 if(!H->code.add_function_table(H->code.ctx,base+pdrva,pdn,(u64)base)){say("Fehlerbehandlung nicht angenommen");return 0;}
 u8*w=base+A_SCHREIBEN;w[0]=0x48;w[1]=0xb8;void*sf=schreiben;memcpy(w+2,&sf,8);w[10]=0xff;w[11]=0xe0;
 if(!umleitrufe(spr+0xc00))return 0;
 wagensperre(spr+0x200);gfx_vt();haken();return 1;}
// ---- Absturzsicherung: liegt die Marke vom letzten Mal noch da, bleibt die Mod aus
static char marke[600];static void setze(int an){if(an){int f=open(marke,O_WRONLY|O_CREAT|O_CLOEXEC,0644);if(f>=0)close(f);}else unlink(marke);}
// Eine Tafel zeigt eine Zeile und schneidet nach 342 Punkten ab (werkzeuge/tafelbreite.py), Umlaute fehlen der Schrift: je Zeile eine Tafel
static void hinweis(const char*t){char b[300];snprintf(b,300,"%s",t);for(char*q=b;*q;q++)if(*q=='\n')*q=' ';say("%s",b);snprintf(b,300,"%s",t);for(char*r,*z=strtok_r(b,"\n",&r);z;z=strtok_r(0,"\n",&r))H->toast(H->ctx,(pengvin_utf8_t){(void*)z,strlen(z)},12000);}
static volatile int gfxda,gezeichnet;static double uhr,naechste;
static void starten(void){if(!access(marke,F_OK)){setze(0);stand=-1;hinweis(tdeutsch()?"Iron Man bleibt dieses Mal aus.\nDas Spiel wurde unerwartet beendet.\nBeim Start danach geht es wieder.":"Iron Man stays off this time.\nThe game closed unexpectedly before.\nIt works again after a restart.");return;}setze(1);hdeutsch();/* die Sprachdatei richtet sich nach der Sprache des Spiels */say("Plugin wird geladen");if(!laden()){stand=-1;return;}int r=((W int(*)(void*,u32,void*))(base+rd32(raw+rd32(raw+60)+24+16)))(base,1,0);say("DllMain %d",r);if(!r){stand=-1;return;}verketten();
 vise_plugin_info_v1 info;memset(&info,0,sizeof info);info.size=sizeof info;r=((W int(*)(void*,void*))(base+A_INIT))(&mh,&info);say("Start %d, Bild an %p",r,base);stand=r||!tick?-1:1;}
static int bereitS;static volatile int drin,taktnr;
static void testlauf(void);
static void vtick(void*u,double dt){if(!stand){if(__atomic_load_n(&bereitS,5)<120)return;u64 gs=0;syscall(SYS_arch_prctl,ARCH_GET_GS,&gs);if(!gs){static int z;if(!z++)say("Takt ohne Windows-Umgebung, Mod bleibt aus");stand=-1;return;}starten();return;}
 if(stand<0)return;static int nt;if(++nt==900)setze(0);{static int sz;if(!sz&&++sz){int de=hdeutsch();tsprache(de);say("Sprache des Spiels: %d, Texte %s",hsprache,de?"Deutsch":"Englisch");}}taktnr++;seh_start(pvhol);{jmp_buf j;if(!_setjmp(j)){seh_rand(&j);seh_rein(1);drin=1;tick(tuser,dt);}seh_rein(0);seh_rand(0);drin=0;}reaktor(base,!rda||H->config.get_bool(H->config.ctx,rcfg));fall_takt(base,!fda||H->config.get_bool(H->config.ctx,fcfg));kam_takt(base,dt);hilfe_takt();uhr+=dt;if(hwunsch){int w=hwunsch;hwunsch=0;hilfe_bauen(w);}
#ifdef TESTLAUF
 testlauf();
#endif
 if(gfxda==1&&ffx_fn&&*(u8*)ffx_fn==0x55&&uhr>naechste){naechste=uhr+1;((W void(*)(double))(base+A_TAKT))(uhr+1e6);if(*(u8*)ffx_fn!=0x55)say("Grafik verbunden");}}
__attribute__((visibility("hidden"))) int vm_init(const vise_host_api_v1*h,vise_plugin_info_v1*i){V=h;void**f=(void**)&h->log;vlog0=f[0];vcap0=f[3];vnat0=f[6];vifc0=f[7];vname0=f[8];if(i){i->size=sizeof*i;i->abi_major=1;i->abi_minor=10;i->name=(vise_str_view_t){"VIronMan (Port)",15};i->version=(vise_str_view_t){PLUGIN_FASSUNG,sizeof PLUGIN_FASSUNG-1};i->author=(vise_str_view_t){"VIronMan",8};}vise_handle_t t;return h->register_tick(h->ctx,vtick,0,&t);}
// ---- Bild
static void kopie(VkCommandBuffer c,res*q,VkImage z,int tiefe){
 if(tiefe){static res*zw;u64 n=q->d.w*q->d.h*4;if(!zw||zw->size<n){rdesc d={1,0,0,n,1,1,1,0,1,0,1,0};zw=mkres(&d,1);}if(!zw||!zw->buf||gfehler)return;VkBufferImageCopy k={0,0,0,{1,0,0,1},{0},{q->d.w,q->d.h,1}};vk_CmdCopyImageToBuffer(c,q->img,1,zw->buf,1,&k);bar(c);k.imageSubresource.aspectMask=2;vk_CmdCopyBufferToImage(c,zw->buf,z,1,1,&k);return;}
 VkImageCopy k={{1,0,0,1},{0},{1,0,0,1},{0},{q->d.w,q->d.h,1}};vk_CmdCopyImage(c,q->img,1,z,1,1,&k);}
static volatile u32 ebr,eho,hudhoch;
#ifdef MESSEN
// Messfassung: jeden Zeichenschritt einzeln, dazwischen Pause, danach Schluss. Uhrzeiten passen zum Kernel-Protokoll.
static int mphase=-1;static double mstart;
static void muhr(const char*t){struct timespec x;clock_gettime(CLOCK_REALTIME,&x);struct tm m;localtime_r(&x.tv_sec,&m);say("[messung] %02d:%02d:%02d.%03ld %s",m.tm_hour,m.tm_min,m.tm_sec,x.tv_nsec/1000000,t);}
static void mbild(const char*n,res*r){static PFN_vkGetDescriptorEXT gd;static int da;if(!da){da=1;gd=(PFN_vkGetDescriptorEXT)mgp(G,"vkGetDescriptorEXT");if(!gd)say("[messung] Adressen nicht abfragbar");}if(!gd||!r->img)return;
 VkDescriptorImageInfo ii={0,view(r,0,0,1,1),VK_IMAGE_LAYOUT_GENERAL};VkDescriptorGetInfoEXT i={VK_STRUCTURE_TYPE_DESCRIPTOR_GET_INFO_EXT,0,VK_DESCRIPTOR_TYPE_SAMPLED_IMAGE,{.pSampledImage=&ii}};u32 w[16]={0};gd(G,&i,32,w);VkMemoryRequirements q={0};vk_GetImageMemoryRequirements(G,r->img,&q);
 say("[messung] %s Format %d %lux%u: Adresse %lx bis %lx, Beschreibung %08x %08x %08x %08x %08x %08x",n,r->vf,r->d.w,r->d.h,((u64)(w[1]&255)<<40|(u64)w[0]<<8),((u64)(w[1]&255)<<40|(u64)w[0]<<8)+q.size,w[0],w[1],w[2],w[3],w[4],w[5]);}
// Uhr laeuft nur, wenn der Anzug wirklich gezeichnet wird: Zeichenschritte zaehlen nur Bilder mit Anzug, Pausen immer.
#ifndef MDAUER
#define MDAUER 20.0
#endif
#define MRUNDEN 4
static double mzeit,mletzt;static int msuch=1;
static int mart(int p){if(p>=MRUNDEN*6)return 7;if(p&1)return 0;static const int o[3]={3,1,5};return o[(p/2%3+p/6)%3];}
static int messen(void){static const char*n[]={"Pause","Anzug zeichnen ohne Rueckkopie","","Anzug zeichnen mit Rueckkopie","","nur Helmanzeige","","fertig, es wird nichts mehr gezeichnet"};double t=jetztS(),d=t-mletzt;mletzt=t;if(d<0||d>0.1)d=0;int alt=mzeit/MDAUER;int a=mart(alt);if(a==0||a==5)mzeit+=d;else if(a!=7&&!msuch)mzeit+=d;int p=mzeit/MDAUER;if(p>MRUNDEN*6)p=MRUNDEN*6;a=mart(p);
 if(p!=mphase&&!(mphase<0&&msuch)){mphase=p;char b[120];snprintf(b,120,"Schritt %d von %d: %s",p+1,MRUNDEN*6,n[a]);muhr(b);if(a&1){for(int i=0;i<3;i++)mbild(i==0?"Spiel Farbe":i==1?"Spiel Tiefe":"Spiel Bewegung",&fremd[i]);for(int i=0;i<nres;i++)if(allr[i])mbild("eigenes",allr[i]);if(hudbild)mbild("Helmanzeige",hudbild);}}return a;}
#endif

static void vorBild(uintptr_t u,const pengvin_pre_upscale_frame_t*f){if(stand!=1||!f||f->size<80||!f->cmd||gfxda<0)return;
 if(!gfxda){void*l=dlopen("libvulkan.so.1",RTLD_NOW);void*mp=l?dlsym(l,"vkGetPhysicalDeviceMemoryProperties"):0;if(!mp){gfxda=-1;return;}static char d[600];snprintf(d,600,"%s/spv",mdir);spvdir=d;gfx_init((VkDevice)f->device,(VkPhysicalDevice)f->physical_device,(PFN_vkGetDeviceProcAddr)f->get_device_proc_addr,mp);gfxda=gfehler?-1:1;{void(*ge)(VkPhysicalDevice,VkPhysicalDeviceProperties*)=dlsym(l,"vkGetPhysicalDeviceProperties");static VkPhysicalDeviceProperties gp;if(ge){ge((VkPhysicalDevice)f->physical_device,&gp);say("Grafikkarte %s, Treiber %x, Fassung %s",gp.deviceName,gp.driverVersion,PORTFASSUNG);}}say("Grafik %ux%u, Fehler %d",f->color_width,f->color_height,gfehler);return;}
 if(!ffx_fn||*(u8*)ffx_fn==0x55)return;VkCommandBuffer c=(VkCommandBuffer)f->cmd;u32 w=f->color_width,h=f->color_height;
 fremdes(0,(VkImage)f->color_image,97,10,w,h,0);VkFormat tf=tiefenart((VkImage)f->depth_image,w,h);fremdes(1,(VkImage)f->depth_image,tf,41,w,h,tf!=100);fremdes(2,(VkImage)f->motion_image,83,34,w,h,0);
#ifdef MESSEN
 int mp=messen();if(!(mp&1)||mp==7)return;if(mp==5){hud_bild(c,ebr,eho);return;}
#endif
#ifdef MESSEN
 int mda=0;
#endif
 bar(c);
 if(gfx_bild(c,w,h,0,0,1,1)){VkImage z[3]={(VkImage)f->color_image,(VkImage)f->depth_image,(VkImage)f->motion_image};VkFormat soll[3]={97,100,83};int gut=1;for(int i=0;i<3;i++)if(!ffx_aus[i]||ffx_aus[i]->vf!=soll[i]||ffx_aus[i]->d.w!=w||ffx_aus[i]->d.h!=h)gut=0;static int z1;if(!z1++&&stand==1){setze(1);}if(++gezeichnet==600)setze(0);if(z1==1)say("erstes Bild mit Anzug, Formate %s",gut?"passen":"passen nicht");
  
#ifdef MESSEN
  mda=1;if(mp==1)gut=0;
#endif
  if(gut){for(int i=0;i<3;i++)if(ffx_aus[i]!=&fremd[i])kopie(c,ffx_aus[i],z[i],i==1&&tf!=100);bar(c);}}
#ifdef MESSEN
 msuch=!mda;if(gfehler){gfxda=-1;muhr("Grafikfehler, Schluss");}return;
#endif
 if(gfehler==0)hud_bild(c,ebr,eho);
 if(gfehler){gfxda=-1;say("Grafikfehler, Anzug wird nicht mehr gezeichnet");}}
static bool maus(uintptr_t u,uint8_t b,int32_t dx,int32_t dy,int32_t r){tasten[1]=b&1;tasten[2]=b>>1&1;tasten[4]=b>>2&1;tasten[5]=b>>3&1;tasten[6]=b>>4&1;
 // Waffenrad: das Plugin will die rohe Mausbewegung und verschluckt sie, solange es offen ist
 if(stand!=1||!base[A_RAD])return false;if(dx|dy){static u8 q;u8 p[48]={0};*(u32*)(p+4)=48;*(int*)(p+0x24)=dx;*(int*)(p+0x28)=dy;((W void(*)(void*,void*))(base+A_MAUS))(p,&q);}return true;}
// Helmanzeige in PengVIns Einblendung legen
static void einbl_(uintptr_t u,const pengvin_overlay_t*o){if(!o||stand!=1||!o->draw_mesh||!o->canvas_update_rect||!o->canvas_draw||!o->push_clip)return;ebr=o->width;eho=o->height;hilfe_zeichnen(o);
#ifdef MESSEN
 if(o->text&&o->measure){char b[120];int g=MRUNDEN*6*MDAUER,z=mzeit;if(z>=g)snprintf(b,120,"%s",hdeutsch()?"Messung fertig, du kannst das Spiel schliessen":"Measurement done");else snprintf(b,120,"Messung %d:%02d / %d:%02d%s",z/60,z%60,g/60,g%60,msuch?"  -  Anzug anlegen":"");htext(o,b,30*o->height/1080.f,20*o->height/1080.f,20*o->height/1080.f,1,0.85f,0.4f,1,0);}
#endif
 if(hudaus||!hudziehen||jetztS()-hudzeit>0.3)return;
 // Belegte Streifen (256x64) liegen auf festen Plaetzen in hoechstens acht Tuechern, uebertragen wird nur, was sich geaendert hat. Gemalt wird 1:1 mit Ausschnitt.
 static struct{u32 id,ort[64],s1[64],s2[64],nr[64];}tu[8];static u16 wo[4096];static u16 sp[STREIFEN];static u32 so[STREIFEN];static u32 gezeigt,n,ng,tw,th;static pengvin_mesh_vertex_t gv[2048*4];static u32 ix[2048*6];static int ixda;
 if(!ixda){static const u8 f[]={0,1,2,2,1,3};for(u32 a=0;a<2048;a++)for(int e=0;e<6;e++)ix[a*6+e]=a*4+f[e];ixda=1;}int i=hud_fertig();
 if(i>=0&&platz[i].nr!=gezeigt){hudliest=i;__atomic_thread_fence(5);const u32*k=(u32*)platz[i].k->map;u32 nr=platz[i].nr;if(k[4]==nr){u32 m=k[0]>STREIFEN?STREIFEN:k[0];u32 will=m+m/16+8;if(will>hudstueck||will+24<hudstueck)hudstueck=will;
  if(m<=platz[i].kopiert){const u32*ks=k+KW_ST,*su=k+KW_SU;n=0;tw=platz[i].w;th=platz[i].h;
   #define ORT(v) (((v)>>16&63)*64+((v)&63))
   for(u32 a=0;a<m;a++){u32 q=wo[ORT(ks[a])];if(q)tu[(q-1)>>6].nr[(q-1)&63]=nr;}
   u32 frei=0;for(u32 a=0;a<m;a++){u32 v=ks[a],q=wo[ORT(v)];if(!q){while(frei<512&&tu[frei>>6].nr[frei&63]==nr)frei++;if(frei>=512)break;u32 t=frei>>6,s=frei&63;if(!tu[t].id){tu[t].id=o->canvas_create(o->ctx,256,4096);static int z;if(z++<8)say("Anzeige: Tuch %u %s",t+1,tu[t].id?"angelegt":"FEHLT");if(!tu[t].id){hudaus=1;hudliest=-1;return;}memset(tu[t].ort,255,256);}
     if(tu[t].ort[s]!=~0u)wo[ORT(tu[t].ort[s])]=0;tu[t].ort[s]=v;tu[t].nr[s]=nr;tu[t].s1[s]=~su[a*2];q=wo[ORT(v)]=frei+1;}
    q--;u32 t=q>>6,s=q&63;if(tu[t].s1[s]!=su[a*2]||tu[t].s2[s]!=su[a*2+1]){if(!o->canvas_update_rect(o->ctx,tu[t].id,0,s*64,256,64,platz[i].z->map+(u64)a*SBYTE,SBYTE,1024)){static int z;if(!z++)say("Anzeige: Streifen nicht angenommen");}tu[t].s1[s]=su[a*2];tu[t].s2[s]=su[a*2+1];hudhoch++;}
    sp[n]=q;so[n++]=v;}
   float sx=o->width/(float)tw,sy=o->height/(float)th;ng=k[5]>2048?2048:k[5];const u32*gk=k+KW_GK,*ge=k+KW_GE;for(u32 a=0;a<ng;a++){float x=(gk[a]&0xffff)*64,y=(gk[a]>>16)*64;for(int e=0;e<4;e++){u32 c=ge[a*4+e];float px=x+(e&1)*64,py=y+(e>>1)*64;if(px>tw)px=tw;if(py>th)py=th;gv[a*4+e]=(pengvin_mesh_vertex_t){px*sx,py*sy,0,0,(c&255)/255.f,(c>>8&255)/255.f,(c>>16&255)/255.f,(c>>24)/255.f};}}
   gezeigt=nr;}}hudliest=-1;}
 if(!tw)return;float sx=o->width/(float)tw,sy=o->height/(float)th;if(ng)o->draw_mesh(o->ctx,0,gv,ng*4,ix,ng*6);
 for(u32 a=0;a<n;a++){u32 t=sp[a]>>6,s=sp[a]&63;float x=(so[a]&0xffff)*256*sx,y=(so[a]>>16)*64*sy;o->push_clip(o->ctx,x,y,256*sx,64*sy);o->canvas_draw(o->ctx,tu[t].id,x,y-s*64*sy,256*sx,4096*sy,1,1,1,1);o->pop_clip(o->ctx);}}
#ifdef TESTLAUF
static u32 tl_bild;
#define TBILD tl_bild++;
#else
#define TBILD
#endif
static void einbl(uintptr_t u,const pengvin_overlay_t*o){TBILD static double s;static u32 n,h0,z;int da=!hudaus&&hudziehen;double a=jetztS();einbl_(u,o);if(!da)return;s+=jetztS()-a;if(++n<1200)return;if(z++<40)say("Helmanzeige %ux%u: Einblendung %.2f ms je Bild, %.1f Kacheln je Bild neu",ebr,eho,s*1000/n,(hudhoch-h0)/(double)n);s=0;n=0;h0=hudhoch;}
static void zu(uintptr_t u){if(stand==1)setze(0);kam_aus();if(ffxplatz&&*ffxplatz==(u64)ffx_mit)schreiben(ffxplatz,&ffxecht,8);}
#include "../../gemeinsam/polizei.h"
#include "../../gemeinsam/behalten.h"
static void takt(uintptr_t u,uint32_t f,double dt,bool da){static double tn;if(da)polizei_takt(stand==1&&base&&base[A_ANZUG]);double tj=jetztS();if(tj>tn){tn=tj+1;tabgleich(ta,TN(ta),tw,TN(tw),0);behalten_merken();}if(hzeig){hzeig=0;hwunsch=3;}if(da)__atomic_add_fetch(&bereitS,1,5);
 // Hat VISE die Mod doch stillgelegt, steht der Takt mitten in der Arbeit: Anzug nicht mehr zeichnen statt haengen bleiben
 static int nr,wie;if(stand==1&&drin&&taktnr==nr){if(++wie>120){stand=-2;base[A_ANZUG]=0;*(int*)(base+A_UEBERGANG)=0;seh_rein(0);setze(0);kdazu=0;hinweis(tdeutsch()?"VIronMan nach einem Fehler gestoppt.\nSpiel neu starten, dann geht es wieder.":"VIronMan stopped after an error.\nRestart the game to use the suit.");}}else wie=0;nr=taktnr;}
static void anmelden(uintptr_t u,pengvin_utf8_t n,pengvin_utf8_t p){char b[1500];int k=snprintf(b,1500,"{\"name\":\"%s\",\"dir\":\"%s\",\"init\":\"0x%lx\",\"shutdown\":\"0x0\"}",mid,mdir,(u64)vm_init);static const char t[]="vise:register_plugin";H->events.emit(H->events.ctx,(pengvin_utf8_t){(void*)t,sizeof t-1},(pengvin_utf8_t){(void*)b,k},1);}
__attribute__((visibility("default"))) bool pengvin_mod_entry(const pengvin_host_api_t*h,pengvin_mod_callbacks_t*c){if(!h||h->abi_version!=PENGVIN_MOD_ABI_VERSION||h->size<offsetof(pengvin_host_api_t,line)||h->title_base!=GAME)return false;static pengvin_host_api_t kop;memcpy(&kop,h,h->size<sizeof kop?h->size:sizeof kop);H=&kop;
 snprintf(mdir,512,"%.*s",(int)h->mod_dir.len,(char*)h->mod_dir.data);snprintf(mid,64,"%.*s",(int)h->mod_id.len,(char*)h->mod_id.data);Dl_info di;if(dladdr((void*)vm_init,&di))dlopen(di.dli_fname,RTLD_NOW|RTLD_NODELETE);
 snprintf(datdir,512,"%.*s",(int)h->data_dir.len,(char*)h->data_dir.data);snprintf(marke,600,"%.*s/startet",(int)h->data_dir.len,(char*)h->data_dir.data);c->size=sizeof*c;c->tick=takt;c->on_mouse=maus;c->shutdown=zu;c->overlay=einbl;static const char r[]="vise:ready";H->events.subscribe(H->events.ctx,(pengvin_utf8_t){(void*)r,sizeof r-1},anmelden,0);anmelden(0,(pengvin_utf8_t){0},(pengvin_utf8_t){0});H->world.register_pre_upscale(H->world.ctx,vorBild,0);
#define U8(t) ((pengvin_utf8_t){(void*)t,sizeof t-1})
 polizei_melden("Police react to Iron Man","Polizei reagiert auf Iron Man","What the suit does counts as yours and can bring you a wanted level. Off: no wanted level while the suit is on.","Was der Anzug anrichtet, gilt als deine Tat und bringt Fahndungssterne. Aus: keine Sterne, solange der Anzug an ist.");
 if(H->config.register_bool){hcfg=H->config.register_bool(H->config.ctx,U8("show_keys"),U8("Show the keys"),U8("Lists the keys and buttons once after the game starts, when the reactor is ready and when the suit first goes on."),true,0,0);hda=1;}if(H->config.register_bool){rcfg=H->config.register_bool(H->config.ctx,U8("pick_reactor"),U8("Pick the reactor every time"),U8("The suit needs the arc reactor picked in the weapon wheel each time. Off: once is enough, as in the original."),true,0,0);rda=1;}
 if(H->config.register_bool){fcfg=H->config.register_bool(H->config.ctx,U8("reactor_fall"),U8("Calm fall with reactor"),U8("When wearing the arc reactor without the suit, fall calmly instead of flailing until you put the suit on."),true,0,0);fda=1;}
 if(H->config.register_int){kcfg=H->config.register_int(H->config.ctx,U8("flight_view"),U8("Wider view in flight"),U8("Degrees added to the camera's view while flying, so the suit looks farther away. 0: as in the original."),12,0,35,1,0,0);kda=1;}
 if(H->config.register_button)H->config.register_button(H->config.ctx,U8("keys_now"),U8("Show the keys now"),U8(""),hknopf,0);
 {char p[640],s[640];snprintf(p,640,"%s/VIronMan.ini",mdir);snprintf(s,640,"%s/VIronMan-default.ini",mdir);behalten_holen(p,s);ergaenzen(p,s);tmelden(p,"Controls - PC","Controls - Controller",ta,TN(ta),tw,TN(tw));/* War schon einmal abgeglichen, gilt eine Aenderung von Hand in der INI; nur beim allerersten Mal schreibt das Menue seine Werte hinein */char g[660];snprintf(g,660,"%s/tasten",tdat);tabgleich(ta,TN(ta),tw,TN(tw),access(g,F_OK)!=0);}return true;}
