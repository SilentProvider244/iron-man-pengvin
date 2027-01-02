// Windows-Funktionen, die VIronMan seit 0.3.2 fuer seine Sprachdateien (VIronMan/lang/*.ini) braucht.
#include <dirent.h>
#include <errno.h>
#include <fnmatch.h>
#include <strings.h>
// ---- UTF-8 nach UTF-16 und zurueck, sonst wie bisher ein Byte je Zeichen
static W int mb2w(u32 cp,u32 f,const u8*s,int n,u16*d,int m){if(cp!=65001)return MB2W_(cp,f,s,n,d,m);if(n<0)n=strlen((char*)s)+1;int k=0;for(int i=0;i<n;){u32 c=s[i++];int z=c<0x80?0:c>=0xc2&&c<0xe0?1:c>=0xe0&&c<0xf0?2:c>=0xf0&&c<0xf5?3:-1,gut=z>=0;
  if(z>0){u32 v=c&(0x3f>>z);int j=0;for(;j<z&&i+j<n&&(s[i+j]&0xc0)==0x80;j++)v=v<<6|(s[i+j]&63);gut=j==z&&!(z==2&&(v<0x800||v>>11==0x1b))&&!(z==3&&(v<0x10000||v>0x10ffff));if(gut){i+=z;c=v;}}
  if(!gut){if(f&8){lasterr=1113;return 0;}c=0xfffd;}
  int l=c>0xffff?2:1;if(m){if(k+l>m){lasterr=122;return 0;}if(l==2){c-=0x10000;d[k]=0xd800|c>>10;d[k+1]=0xdc00|(c&1023);}else d[k]=c;}k+=l;}return k;}
static W int w2mb(u32 cp,u32 f,const u16*s,int n,u8*d,int m,void*a,void*b){if(cp!=65001)return W2MB_(cp,f,s,n,d,m,a,b);if(n<0){n=0;while(s[n++]);}int k=0;for(int i=0;i<n;){u32 c=s[i++];if(c>>10==0x36&&i<n&&s[i]>>10==0x37)c=0x10000+((c&1023)<<10|(s[i++]&1023));else if(c>>11==0x1b)c=0xfffd;
  int l=c<128?1:c<2048?2:c<65536?3:4;if(m){if(k+l>m){lasterr=122;return 0;}static const u8 kopf[5]={0,0,0xc0,0xe0,0xf0};for(int j=l-1;j;j--,c>>=6)d[k+j]=0x80|(c&63);d[k]=l==1?c:kopf[l]|c;}k+=l;}return k;}
static W int normal(int form,const u16*s,int n,u16*d,int m){if(n<0){n=0;while(s[n++]);}if(!m)return n;if(m<n){lasterr=122;return 0;}memcpy(d,s,n*2);return n;}
// ---- Dateien. Windows unterscheidet Gross und Klein nicht: fehlt ein Name genau so, zaehlt der gleichlautende
static int dsuche(const char*ordner,const char*muster,char*o,int c){DIR*v=opendir(*ordner?ordner:"/");if(!v)return 0;int da=0;for(struct dirent*e;e=readdir(v);)if(*e->d_name!='.'&&!fnmatch(muster,e->d_name,FNM_CASEFOLD|FNM_NOESCAPE)&&(!da||strcmp(e->d_name,o)<0)){snprintf(o,c,"%s",e->d_name);da=1;}closedir(v);return da;}
static void wpfad(const u16*n,char*p){char a[1024];w2a(n,a,1024);lpath(a,p);}
static void wpfadda(const u16*n,char*p){wpfad(n,p);if(!access(p,F_OK))return;char*q=strrchr(p,'/');if(!q||strpbrk(q,"*?["))return;char o[256];*q=0;int da=dsuche(p,q+1,o,256);*q='/';if(da&&strlen(o)==strlen(q+1))strcpy(q+1,o);}
static W void* dauf(const u16*n,u32 acc,u32 sh,void*s,u32 disp,u32 fl,void*t){char p[1024];wpfadda(n,p);return CreateFileA_(p,acc,sh,s,disp,fl,t);}
static W int dattr(const u16*n,int l,u32*o){char p[1024];wpfadda(n,p);return FAttr_(p,l,o);}
static W u32 dgross(void*h,u32*hi){u64 g=0;FSize_(h,&g);if(hi)*hi=g>>32;return g;}
static W int dordner(const u16*n,void*s){char p[1024];wpfad(n,p);if(!mkdir(p,0755))return 1;lasterr=errno==EEXIST?183:3;return 0;}
#define SUCHE ((void*)0x7b000001)
// Das Plugin nimmt nur den ersten Treffer (de-*.ini)
static W void* derste(const u16*n,u32*o){char p[1024],t[256];wpfad(n,p);char*q=strrchr(p,'/');if(q){*q=0;if(dsuche(p,q+1,t,256)){memset(o,0,592);o[0]=32;a2w(t,(u16*)(o+11),260);return SUCHE;}}lasterr=2;return (void*)-1;}
static W int dnaechste(void*h,void*o){lasterr=18;return 0;} static W int dzu(void*h){return 1;}
// ---- Sprache: statt der Sprache von Windows zaehlt die des Spiels (joaat des Kuerzels)
static int hsprache;
static u32 kjoaat(const char*s){u32 h=0;for(;*s;s++){h+=(u8)*s|32*(*s>='A'&&*s<='Z');h+=h<<10;h^=h>>6;}h+=h<<3;h^=h>>11;return h+(h<<15);}
static const struct{const char*k;u16 id;const char*n;}spr[]={{"en",0x409,"en-US"},{"de",0x407,"de-DE"},{"fr",0x40c,"fr-FR"},{"es",0xc0a,"es-ES"},{"es-mx",0x80a,"es-MX"},{"it",0x410,"it-IT"},{"pt",0x416,"pt-BR"},{"pt-br",0x416,"pt-BR"},{"ru",0x419,"ru-RU"},{"pl",0x415,"pl-PL"},{"ja",0x411,"ja-JP"},{"ko",0x412,"ko-KR"},{"zh",0x804,"zh-CN"},{"zh-cn",0x804,"zh-CN"},{"zh-hans",0x804,"zh-CN"},{"zh-tw",0x404,"zh-TW"},{"zh-hant",0x404,"zh-TW"}};
static W u16 uisprache(void){if(hsprache==2)return 0x407;for(u32 i=0;i<sizeof spr/sizeof*spr;i++)if((u32)hsprache==kjoaat(spr[i].k)||(u32)hsprache==kjoaat(spr[i].n))return spr[i].id;return 0x409;}
static W int lcname(u32 id,u16*o,int n,u32 f){for(u32 i=0;i<sizeof spr/sizeof*spr;i++)if(spr[i].id==id){int l=strlen(spr[i].n)+1;if(n&&!a2w(spr[i].n,o,n))return 0;return l;}return 0;}
// ---- Arbeit im Hintergrund: ein eigener Windows-Faden von PengVIn statt dessen Sammelbecken
static void*import(const char*);
static W u32 tplauf(void*p){void*a[2];memcpy(a,p,16);free(p);((W void(*)(void*,void*))a[0])(0,a[1]);return 0;}
static W int tpool(void*f,void*c,void*umg){static W void*(*neu)(void*,u64,void*,void*,u32,u32*);if(!neu)neu=import("CreateThread");void**a=malloc(16);if(!neu||!a){free(a);return 0;}a[0]=f;a[1]=c;u32 id=0;void*h=neu(0,0,tplauf,a,0,&id);if(!h){free(a);return 0;}closeM(h);return 1;}
// ---- Zusammengesetzte Schriften (Arabisch, Thai, Hindi) formt Windows mit Uniscribe. Das gibt es hier nicht: Das Plugin laesst solche Zeichen dann leer
static W int unein(void){return (int)0x80004005;} static W int unfrei(void*p){return 0;} static W int modinfo(void*p,void*m,void*o,u32 n){return 0;}
