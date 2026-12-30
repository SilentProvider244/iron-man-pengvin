// Helmanzeige: das Plugin zeichnet sie in ein eigenes Bild statt in die Bildkette. Belegte Kacheln gehen in PengVIns Einblendung.
#include <time.h>
#include <sched.h>
#define PLAETZE 4
static struct{res*k,*z;VkDescriptorSet ds;u32 nr,w,h;}platz[PLAETZE];
static res*hudbild;static u32 hudw,hudh,hudnr;static volatile int hudda,hudaus;static int hudziehen;static volatile int hudliest=-1,hudneu=-1;static volatile double hudzeit;
static VkDescriptorSetLayout hdsl;static VkPipelineLayout hpl;static VkPipeline hpipe;static VkDescriptorPool hpool;static obj kette,schlange,*schlangenzeiger=&schlange;
static double jetztS(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec*1e-9;}
static W long KQi_(obj*o,const void*iid,void**out){*out=o;o->ref++;return 0;}
static W long KDesc_(obj*o,u32*d){memset(d,0,72);d[0]=hudw;d[1]=hudh;d[4]=28;d[7]=1;d[9]=0x20;d[10]=2;d[14]=1;d[15]=4;return 0;}
static W long KBuf_(obj*o,u32 i,const void*iid,void**out){*out=hudbild;hudbild->o.ref++;return 0;} static W u32 KIdx_(obj*o){return 0;}
static W u32* QDesc_(obj*o,u32*d){memset(d,0,16);return d;} static W void QExec_(obj*o,u32 n,void**l){} static W long QSig_(obj*o,fence_*f,u64 v){f->v=v;return 0;}
static int hud_init(u32 w,u32 h){
 if(!hpipe){S(oKETTE,0,KQi_);S(oQUEUE,0,KQi_);S(oKETTE,0x48,KBuf_);S(oKETTE,0x60,KDesc_);S(oKETTE,0x120,KIdx_);S(oQUEUE,0x50,QExec_);S(oQUEUE,0x70,QSig_);S(oQUEUE,0x90,QDesc_);kette=(obj){vt[oKETTE],oKETTE,1};schlange=(obj){vt[oQUEUE],oQUEUE,1};
  char p[700];snprintf(p,700,"%s/kacheln.spv",spvdir);int f=open(p,O_RDONLY);struct stat s;if(f<0||fstat(f,&s)){say("kacheln.spv fehlt");return 0;}u32*c=malloc(s.st_size);int ok=read(f,c,s.st_size)==s.st_size;close(f);VkShaderModule m=0;VkShaderModuleCreateInfo ci={VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO,0,0,s.st_size,c};if(ok)VK(vk_CreateShaderModule(G,&ci,0,&m));free(c);if(!m)return 0;
  VkDescriptorSetLayoutBinding b[3]={{0,3,1,0x20},{1,7,1,0x20},{2,7,1,0x20}};VkDescriptorSetLayoutCreateInfo l={VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO,0,0,3,b};VK(vk_CreateDescriptorSetLayout(G,&l,0,&hdsl));VkPushConstantRange pr={0x20,0,4};VkPipelineLayoutCreateInfo pl={VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO,0,0,1,&hdsl,1,&pr};VK(vk_CreatePipelineLayout(G,&pl,0,&hpl));
  VkComputePipelineCreateInfo cc={VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO,0,0,{VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO,0,0,0x20,m,"main"},hpl};VK(vk_CreateComputePipelines(G,0,1,&cc,0,&hpipe));
  VkDescriptorPoolSize z[]={{3,PLAETZE},{7,2*PLAETZE}};VkDescriptorPoolCreateInfo pc={VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO,0,0,PLAETZE,2,z};VK(vk_CreateDescriptorPool(G,&pc,0,&hpool));
  for(int i=0;i<PLAETZE;i++){rdesc k={1,0,0,32+4*4096+4*2048+4*2048+16*2048,1,1,1,0,1,0,1,0},q={1,0,0,2048ull*4096*4,1,1,1,0,1,0,1,0};platz[i].k=mkres(&k,3);platz[i].z=mkres(&q,3);memset(platz[i].k->map,0,k.w);VkDescriptorSetAllocateInfo a={VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO,0,hpool,1,&hdsl};VK(vk_AllocateDescriptorSets(G,&a,&platz[i].ds));}
  if(gfehler)return 0;}
 // Groesse gewechselt: neues Bild, das alte bleibt liegen, bis die Karte sicher damit fertig ist (hoechstens ein paar Mal je Sitzung)
 static int wechsel;if(++wechsel>12)return 0;rdesc d={3,0,0,w,h,1,1,28,1,0,0,5};hudbild=mkres(&d,1);if(gfehler)return 0;hudw=w;hudh=h;hudneu=-1;return 1;}
static int hud_satz(int i){static res*satz[PLAETZE];if(satz[i]==hudbild)return 1;VkDescriptorImageInfo ii={0,view(hudbild,28,0,1,1),1};VkDescriptorBufferInfo b1={platz[i].k->buf,0,~0ull},b2={platz[i].z->buf,0,~0ull};VkWriteDescriptorSet w[3]={{VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET,0,platz[i].ds,0,0,1,3,&ii},{VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET,0,platz[i].ds,1,0,1,7,0,&b1},{VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET,0,platz[i].ds,2,0,1,7,0,&b2}};vk_UpdateDescriptorSets(G,3,w,0,0);satz[i]=hudbild;return 1;}
static void schritt(VkCommandBuffer c,u32 s){vk_CmdPushConstants(c,hpl,0x20,0,4,&s);}
// zeichnet die Anzeige auf cmd; w und h sind die Groesse der Einblendung
static void hud_bild(VkCommandBuffer c,u32 w,u32 h){
 if(hudaus||!hudda||w<640||h<360||w>8192||h>8192||base[0x24fcf4])return;w&=~1u;h&=~1u;while(w>3840||h>2160){w=w*3/4;h=h*3/4;}
 if((!hudbild||w!=hudw||h!=hudh)&&!hud_init(w,h)){hudaus=1;say("Helmanzeige nicht verfuegbar");return;}
 int i=-1;for(int k=1;k<=PLAETZE;k++){int j=(hudnr+k)%PLAETZE;if(j!=hudliest&&j!=hudneu){i=j;break;}}if(i<0)return;if(platz[i].nr&&((volatile u32*)platz[i].k->map)[4]!=platz[i].nr&&hudnr-platz[i].nr<8)return;
 int64_t*schloss=(int64_t*)(base+0x24fd18);if(!TryAcquireSRWLockExclusive_(schloss))return;
 bereit(c);VkClearColorValue null={0};VkImageSubresourceRange r={1,0,1,0,1};vk_CmdClearColorImage(c,hudbild->img,1,&null,1,&r);bar(c);
 *(u64*)(base+0x24fce0)=(u64)&schlangenzeiger-(u64)&kette;*(u64*)(base+0x3b8ba8)=0;base[0x203778]=1;hudcmd=c;int v=hudzieh;((W void(*)(void*))(base+0x914d0))(&kette);hudcmd=0;__atomic_store_n(schloss,0,5);bar(c);
 hudzeit=jetztS();if(base[0x24fcf4]){hudaus=1;say("Helmanzeige: Plugin hat abgeschaltet");}if(v==hudzieh){hudziehen=0;hudneu=-1;return;}
 hud_satz(i);u32 nr=++hudnr;if(!nr)nr=hudnr=1;platz[i].nr=nr;platz[i].w=w;platz[i].h=h;res*k=platz[i].k;vk_CmdFillBuffer(c,k->buf,0,32+4*4096,0);bar(c);vk_CmdBindPipeline(c,1,hpipe);vk_CmdBindDescriptorSets(c,1,hpl,0,1,&platz[i].ds,0,0);
 schritt(c,0);vk_CmdDispatch(c,(w+7)/8,(h+7)/8,1);bar(c);schritt(c,1);vk_CmdDispatch(c,1,1,1);bar(c);schritt(c,2);vk_CmdDispatchIndirect(c,k->buf,4);bar(c);vk_CmdFillBuffer(c,k->buf,16,4,nr);
 VkMemoryBarrier m={VK_STRUCTURE_TYPE_MEMORY_BARRIER,0,0x10000,0x2000};vk_CmdPipelineBarrier(c,0x10000,0x4000,0,1,&m,0,0,0,0);hudziehen=1;}
// neuestes fertiges Bild suchen; der Platz bleibt gesperrt, bis hud_frei gerufen wird
static int hud_fertig(void){int b=-1;for(int i=0;i<PLAETZE;i++)if(platz[i].k&&platz[i].nr&&((volatile u32*)platz[i].k->map)[4]==platz[i].nr&&(b<0||(int)(platz[i].nr-platz[b].nr)>0))b=i;return b;}
