// Ersatz fuer die GDI-Funktionen, mit denen das Plugin seine Buchstaben malt: FreeType liefert dieselben Graustufen.
#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_MULTIPLE_MASTERS_H
static struct{FT_Error(*Init)(FT_Library*);FT_Error(*New)(FT_Library,const char*,FT_Long,FT_Face*);FT_Error(*Size)(FT_Face,FT_UInt,FT_UInt);FT_Error(*Load)(FT_Face,FT_ULong,FT_Int32);FT_Error(*LoadNr)(FT_Face,FT_UInt,FT_Int32);FT_UInt(*Nr)(FT_Face,FT_ULong);FT_Error(*Var)(FT_Face,FT_UInt,FT_Fixed*);FT_Error(*MM)(FT_Face,FT_MM_Var**);}ft;
static FT_Library ftlib;static char datdir[512];typedef struct{FT_Face f;u16 name[64];char gefragt[64];int px;}schrift; // name bleibt leer, wenn es die Schrift nicht gibt: daran merkt das Plugin, dass es die naechste nehmen muss
// Seit 0.3.2 malt ein zweiter Faden Buchstaben nach: je Zeichenflaeche eine gewaehlte Schrift, FreeType hinter einer Sperre
typedef struct{schrift*s;}flaeche;static pthread_mutex_t ftm=PTHREAD_MUTEX_INITIALIZER;
static int ft_da(void){static int s;if(s)return s>0;s=-1;void*l=dlopen("libfreetype.so.6",RTLD_NOW);if(!l){say("FreeType fehlt, Helmanzeige ohne Schrift");return 0;}
 *(void**)&ft.Init=dlsym(l,"FT_Init_FreeType");*(void**)&ft.New=dlsym(l,"FT_New_Face");*(void**)&ft.Size=dlsym(l,"FT_Set_Pixel_Sizes");*(void**)&ft.Load=dlsym(l,"FT_Load_Char");*(void**)&ft.LoadNr=dlsym(l,"FT_Load_Glyph");*(void**)&ft.Nr=dlsym(l,"FT_Get_Char_Index");*(void**)&ft.Var=dlsym(l,"FT_Set_Var_Design_Coordinates");*(void**)&ft.MM=dlsym(l,"FT_Get_MM_Var");
 if(!ft.Init||!ft.New||!ft.Size||!ft.Load||!ft.LoadNr||!ft.Nr||ft.Init(&ftlib))return 0;s=1;return 1;}
static FT_Face oeffne(const char*datei,char*wo){const char*home=getenv("HOME");char p[900];FT_Face f=0;for(int i=0;i<6;i++){switch(i){case 0:snprintf(p,900,"%s/%s",datdir,datei);break;case 1:snprintf(p,900,"%s/%s",mdir,datei);break;case 2:snprintf(p,900,"%s/.local/share/fonts/%s",home?home:"",datei);break;case 3:snprintf(p,900,"/mnt/c/Windows/Fonts/%s",datei);break;case 4:snprintf(p,900,"/usr/share/fonts/%s",datei);break;default:snprintf(p,900,"/usr/share/fonts/TTF/%s",datei);}
  if(!access(p,R_OK)&&!ft.New(ftlib,p,0,&f)){snprintf(wo,900,"%s",p);return f;}}return 0;}
// Weitere Schriften, nach denen das Plugin fuer fremde Zeichen fragt: Datei von Windows, sonst eine freie
#define CJK "noto-cjk/NotoSansCJK-Regular.ttc","opentype/noto/NotoSansCJK-Regular.ttc","google-noto-sans-cjk-fonts/NotoSansCJK-Regular.ttc"
static const struct{const char*n,*d[5];}mehr[]={{"Microsoft YaHei",{"msyh.ttc",CJK}},{"Microsoft JhengHei",{"msjh.ttc",CJK}},{"Yu Gothic UI",{"YuGothR.ttc",CJK}},{"Malgun Gothic",{"malgun.ttf",CJK}},{"Meiryo",{"meiryo.ttc"}},{"MS Gothic",{"msgothic.ttc"}},{"SimSun",{"simsun.ttc"}},{"Segoe UI Semibold",{"seguisb.ttf"}},{"Segoe UI Symbol",{"seguisym.ttf"}},{"Arial",{"arial.ttf"}},{"Tahoma",{"tahoma.ttf"}}};
static const char*frei[]={"noto/NotoSans-SemiCondensed.ttf","noto/NotoSans-Regular.ttf","TTF/DejaVuSansCondensed.ttf","truetype/dejavu/DejaVuSansCondensed.ttf","dejavu/DejaVuSansCondensed.ttf","liberation/LiberationSans-Regular.ttf","TTF/LiberationSans-Regular.ttf","truetype/liberation/LiberationSans-Regular.ttf","google-noto/NotoSans-Regular.ttf","google-noto-vf/NotoSans[wght].ttf","dejavu-sans-fonts/DejaVuSansCondensed.ttf","dejavu-sans-fonts/DejaVuSans.ttf","liberation-sans-fonts/LiberationSans-Regular.ttf","liberation-sans/LiberationSans-Regular.ttf","gnu-free/FreeSans.otf",0};
static FT_Face schriftdatei(const char*n,char*wo){int leicht=strcasestr(n,"light")!=0;if(strcasestr(n,"bahnschrift"))return oeffne("bahnschrift.ttf",wo);FT_Face f=0;
 if(!strcasecmp(n,"Segoe UI")||!strcasecmp(n,"Segoe UI Light")){f=oeffne(leicht?"segoeuil.ttf":"segoeui.ttf",wo);/* nichts von Windows da: eine freie Schrift nehmen */for(int k=0;frei[k]&&!f;k++)f=oeffne(frei[k],wo);return f;}
 for(u32 i=0;i<sizeof mehr/sizeof*mehr;i++)if(!strcasecmp(n,mehr[i].n))for(int k=0;k<5&&mehr[i].d[k]&&!f;k++)f=oeffne(mehr[i].d[k],wo);return f;}
static W void* gdiDC(void*x){pthread_mutex_lock(&ftm);int da=ft_da();pthread_mutex_unlock(&ftm);return da?calloc(1,sizeof(flaeche)):0;} static W int gdiDCweg(void*d){free(d);return 1;}
// Gleiche Schrift in gleicher Groesse nur einmal oeffnen, das Plugin fragt fuer jeden Schwung Zeichen neu
static schrift*gdiholen(const u16*name,int px){static schrift*alle[96];static int na;char n[64],wo[900]="";w2a(name,n,64);for(int i=0;i<na;i++)if(alle[i]->px==px&&!strcmp(alle[i]->gefragt,n))return alle[i];
 schrift*x=calloc(1,sizeof*x);if(!x)return 0;x->f=schriftdatei(n,wo);x->px=px;int leicht=strcasestr(n,"light")!=0;
 if(x->f&&strcasestr(n,"bahnschrift")&&ft.Var&&ft.MM){FT_MM_Var*m=0;if(!ft.MM(x->f,&m)&&m){FT_Fixed k[8]={0};for(u32 a=0;a<m->num_axis&&a<8;a++){k[a]=m->axis[a].def;if(m->axis[a].tag==0x77676874)k[a]=(leicht?300:400)<<16;if(m->axis[a].tag==0x77647468)k[a]=strcasestr(n,"semicondensed")?(FT_Fixed)(87.5*65536):100<<16;if(k[a]<m->axis[a].minimum)k[a]=m->axis[a].minimum;if(k[a]>m->axis[a].maximum)k[a]=m->axis[a].maximum;}ft.Var(x->f,m->num_axis<8?m->num_axis:8,k);}}
 snprintf(x->gefragt,64,"%s",n);if(x->f){ft.Size(x->f,0,px);for(int k=0;k<63&&name[k];k++)x->name[k]=name[k];}if(na<96)alle[na++]=x;if(px)say("Schrift %s, %d: %s",n,px,x->f?wo:"nicht da");return x;}
static W void* gdiFont(int h,int w,int e,int o,int gewicht,u32 i,u32 u,u32 s,u32 cs,u32 op,u32 cp,u32 q,u32 pf,const u16*name){pthread_mutex_lock(&ftm);schrift*x=ft_da()?gdiholen(name,h<0?-h:h):0;pthread_mutex_unlock(&ftm);return x;}
// Nur die Frage, ob es die Schrift gibt (LOGFONTW: Name bei +28)
static W int gdiEnum(void*dc,u8*lf,W int(*cb)(void*,void*,u32,u64),u64 p,u32 f){static u8 leer[512];pthread_mutex_lock(&ftm);schrift*x=ft_da()?gdiholen((u16*)(lf+28),16):0;int da=x&&x->f;pthread_mutex_unlock(&ftm);return da?cb(lf,leer,4,p):1;}
static W void* gdiSel(flaeche*dc,void*o){if(!dc)return 0;void*a=dc->s;if((u64)o>0x10000)dc->s=o;return a?a:(void*)0x6002;}
static W int gdiName(flaeche*dc,int n,u16*o){int k=0;if(dc&&dc->s)for(;k<n-1&&dc->s->name[k];k++)o[k]=dc->s->name[k];o[k]=0;return k+1;}
static W u32 gdiNr(flaeche*dc,const u16*s,int n,u16*o,u32 f){if(!dc||!dc->s||!dc->s->f)return ~0u;pthread_mutex_lock(&ftm);for(int i=0;i<n;i++){u32 g=ft.Nr(dc->s->f,s[i]);o[i]=g?g:f&1?0xffff:0;}pthread_mutex_unlock(&ftm);return n;}
// fmt 6: 65 Graustufen, mit 0x80 ist z die Nummer in der Schrift statt des Zeichens
static W u32 gdiGlyph(flaeche*dc,u32 z,u32 fmt,u32*gm,u32 cb,u8*b,void*mat){if(!dc||!dc->s||!dc->s->f)return ~0u;FT_Face F=dc->s->f;u32 r=~0u;pthread_mutex_lock(&ftm);int lf=FT_LOAD_RENDER|FT_LOAD_NO_HINTING|FT_LOAD_NO_BITMAP;if(fmt&0x80?ft.LoadNr(F,z,lf):ft.Load(F,z,lf))goto aus;FT_GlyphSlot g=F->glyph;u32 w=g->bitmap.width,h=g->bitmap.rows,zl=(w+3)&~3u;
 gm[0]=w?w:1;gm[1]=h?h:1;gm[2]=g->bitmap_left;gm[3]=g->bitmap_top;((short*)gm)[8]=(short)((g->advance.x+32)>>6);((short*)gm)[9]=0;if(!w||!h){r=0;goto aus;}r=zl*h;if(!b)goto aus;if(cb<zl*h){r=~0u;goto aus;}
 memset(b,0,zl*h);for(u32 y=0;y<h;y++)for(u32 x=0;x<w;x++)b[y*zl+x]=(g->bitmap.buffer[(int)y*g->bitmap.pitch+x]*64+127)/255;
 aus:pthread_mutex_unlock(&ftm);return r;}
static W int gdiEins(void*o){return 1;}static W void* gdiStock(int n){return (void*)0x6003;}
