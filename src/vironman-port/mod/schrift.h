// Ersatz fuer die acht GDI-Funktionen, mit denen das Plugin seine Buchstaben malt: FreeType liefert dieselben Graustufen.
#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_MULTIPLE_MASTERS_H
static struct{FT_Error(*Init)(FT_Library*);FT_Error(*New)(FT_Library,const char*,FT_Long,FT_Face*);FT_Error(*Size)(FT_Face,FT_UInt,FT_UInt);FT_Error(*Load)(FT_Face,FT_ULong,FT_Int32);FT_Error(*Var)(FT_Face,FT_UInt,FT_Fixed*);FT_Error(*MM)(FT_Face,FT_MM_Var**);}ft;
static FT_Library ftlib;static char datdir[512];typedef struct{FT_Face f;u16 name[64];}schrift;static schrift*jetzt;
static int ft_da(void){static int s;if(s)return s>0;s=-1;void*l=dlopen("libfreetype.so.6",RTLD_NOW);if(!l){say("FreeType fehlt, Helmanzeige ohne Schrift");return 0;}
 *(void**)&ft.Init=dlsym(l,"FT_Init_FreeType");*(void**)&ft.New=dlsym(l,"FT_New_Face");*(void**)&ft.Size=dlsym(l,"FT_Set_Pixel_Sizes");*(void**)&ft.Load=dlsym(l,"FT_Load_Char");*(void**)&ft.Var=dlsym(l,"FT_Set_Var_Design_Coordinates");*(void**)&ft.MM=dlsym(l,"FT_Get_MM_Var");
 if(!ft.Init||!ft.New||!ft.Size||!ft.Load||ft.Init(&ftlib))return 0;s=1;return 1;}
static FT_Face oeffne(const char*datei,char*wo){const char*home=getenv("HOME");char p[900];FT_Face f=0;for(int i=0;i<6;i++){switch(i){case 0:snprintf(p,900,"%s/%s",datdir,datei);break;case 1:snprintf(p,900,"%s/%s",mdir,datei);break;case 2:snprintf(p,900,"%s/.local/share/fonts/%s",home?home:"",datei);break;case 3:snprintf(p,900,"/mnt/c/Windows/Fonts/%s",datei);break;case 4:snprintf(p,900,"/usr/share/fonts/%s",datei);break;default:snprintf(p,900,"/usr/share/fonts/TTF/%s",datei);}
  if(!access(p,R_OK)&&!ft.New(ftlib,p,0,&f)){snprintf(wo,900,"%s",p);return f;}}return 0;}
static W void* gdiDC(void*x){return ft_da()?(void*)0x6001:0;}
static W void* gdiFont(int h,int w,int e,int o,int gewicht,u32 i,u32 u,u32 s,u32 cs,u32 op,u32 cp,u32 q,u32 pf,const u16*name){
 char n[64],wo[900]="";w2a(name,n,64);int leicht=strcasestr(n,"light")!=0,bahn=strcasestr(n,"bahnschrift")!=0;schrift*x=calloc(1,sizeof*x);
 x->f=oeffne(bahn?"bahnschrift.ttf":leicht?"segoeuil.ttf":"segoeui.ttf",wo);
 if(x->f&&bahn&&ft.Var&&ft.MM){FT_MM_Var*m=0;if(!ft.MM(x->f,&m)&&m){FT_Fixed k[8]={0};for(u32 a=0;a<m->num_axis&&a<8;a++){k[a]=m->axis[a].def;if(m->axis[a].tag==0x77676874)k[a]=(leicht?300:400)<<16;if(m->axis[a].tag==0x77647468)k[a]=strcasestr(n,"semicondensed")?(FT_Fixed)(87.5*65536):100<<16;if(k[a]<m->axis[a].minimum)k[a]=m->axis[a].minimum;if(k[a]>m->axis[a].maximum)k[a]=m->axis[a].maximum;}ft.Var(x->f,m->num_axis<8?m->num_axis:8,k);}}
 // nichts von Windows da: eine freie Schrift nehmen und unter dem gewuenschten Namen ausgeben
 static const char*frei[]={"noto/NotoSans-SemiCondensed.ttf","noto/NotoSans-Regular.ttf","TTF/DejaVuSansCondensed.ttf","truetype/dejavu/DejaVuSansCondensed.ttf","dejavu/DejaVuSansCondensed.ttf","liberation/LiberationSans-Regular.ttf","TTF/LiberationSans-Regular.ttf","truetype/liberation/LiberationSans-Regular.ttf","gnu-free/FreeSans.otf",0};
 if(!x->f&&!bahn)for(int k=0;frei[k]&&!x->f;k++)x->f=oeffne(frei[k],wo);
 if(x->f){ft.Size(x->f,0,h<0?-h:h);for(int k=0;k<63&&name[k];k++)x->name[k]=name[k];}say("Schrift %s: %s",n,x->f?wo:"nicht da");return x;}
static W void* gdiSel(void*dc,void*o){void*a=jetzt;if((u64)o>0x10000)jetzt=o;return a?a:(void*)0x6002;}
static W int gdiName(void*dc,int n,u16*o){int k=0;if(jetzt)for(;k<n-1&&jetzt->name[k];k++)o[k]=jetzt->name[k];o[k]=0;return k+1;}
static W u32 gdiGlyph(void*dc,u32 z,u32 fmt,u32*gm,u32 cb,u8*b,void*mat){if(!jetzt||!jetzt->f||ft.Load(jetzt->f,z,FT_LOAD_RENDER|FT_LOAD_NO_HINTING|FT_LOAD_NO_BITMAP))return ~0u;FT_GlyphSlot g=jetzt->f->glyph;u32 w=g->bitmap.width,h=g->bitmap.rows,zl=(w+3)&~3u;
 gm[0]=w?w:1;gm[1]=h?h:1;gm[2]=g->bitmap_left;gm[3]=g->bitmap_top;((short*)gm)[8]=(short)((g->advance.x+32)>>6);((short*)gm)[9]=0;if(!w||!h)return 0;if(!b)return zl*h;if(cb<zl*h)return ~0u;
 memset(b,0,zl*h);for(u32 y=0;y<h;y++)for(u32 x=0;x<w;x++)b[y*zl+x]=(g->bitmap.buffer[(int)y*g->bitmap.pitch+x]*64+127)/255;return zl*h;}
static W int gdiEins(void*o){return 1;}static W void* gdiStock(int n){return (void*)0x6003;}
