// Ruhiger Fall ohne Fallschirm, solange der Arc-Reaktor auf der Brust sitzt und der Anzug noch aus ist.
// Hashes aus native_catalog.rs / natives.1.0.2.1.json und mit dis.py in text.bin geprueft.
static void fall_takt(u8*b,int an){
 static int aktiv;
 if(!an||!b[0x3955d3]||b[0x3955d4]||*(int*)(b+0x3955d8)){aktiv=0;return;}
 vise_native_ctx_v1 x={sizeof x};x.arg_count=0;
 if(vnat0(V->ctx,0x6471f11ff69d8a77,&x)||x.return_count<2||!(x.returns[0]|x.returns[1])){aktiv=0;return;}
 u64 p0=x.returns[0],p1=x.returns[1];
 #define NBOOL(h,v) do{vise_native_ctx_v1 q={sizeof q};q.arg_count=2;q.args[0]=p0;q.args[1]=p1;if(vnat0(V->ctx,(h),&q)||!q.return_count){aktiv=0;return;}v=(int)q.returns[0];}while(0)
 int fall=0,frei=0,rag=0;NBOOL(0x0e3b205c046d5efd,fall);
 if(!fall){aktiv=0;return;}
 NBOOL(0xf0e3edff82317425,frei);
 if(frei){aktiv=1;return;}
 NBOOL(0xa7e3a4aab81b1688,rag);
 if(rag){aktiv=0;return;}
 vise_native_ctx_v1 ps={sizeof ps};ps.arg_count=2;ps.args[0]=p0;ps.args[1]=p1;
 if(vnat0(V->ctx,0x833686498630267d,&ps)||!ps.return_count||(int)ps.returns[0]>=0){aktiv=0;return;}
 vise_native_ctx_v1 hg={sizeof hg};hg.arg_count=3;hg.args[0]=p0;hg.args[1]=p1;hg.args[2]=1;
 if(vnat0(V->ctx,0x5f709c16f2c4a451,&hg)||!hg.return_count){aktiv=0;return;}
 float h=0;memcpy(&h,&hg.returns[0],4);
 if(h<=3.5f){aktiv=0;return;}
 vise_native_ctx_v1 vl={sizeof vl};vl.arg_count=3;vl.args[0]=p0;vl.args[1]=p1;vl.args[2]=0;
 if(vnat0(V->ctx,0x27306b56b7fa2d4e,&vl)||vl.return_count<2){aktiv=0;return;}
 float vz=0;memcpy(&vz,(u8*)&vl.returns[1],4);
 if(vz>=-4.0f)return;
 if(!aktiv){
  vise_native_ctx_v1 sk={sizeof sk};sk.arg_count=2;sk.args[0]=p0;sk.args[1]=p1;
  vnat0(V->ctx,0x1ac94f5f9fe8c930,&sk);
  aktiv=1;
  say("Ruhiger Fall mit Reaktor gestartet (Hoehe %.1f m, vz %.1f)",h,vz);
 }
 #undef NBOOL
}
