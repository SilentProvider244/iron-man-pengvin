// N soll nur mit im Waffenrad gewaehltem Reaktor gehen. Das Original laesst ihn nach dem ersten Waehlen fuer immer auf der Brust.
// Hier kommt er wieder ab, sobald der Anzug abgelegt ist oder Stand bzw. Figur gewechselt wurde.
// 0x3955d3 Reaktor auf der Brust, d4 Anzug an, d8 Uebergang (1 kommt, -1 geht), 0x3d4590 Figur (16 Byte)
static void reaktor(u8*b,int an){static int getragen;static u64 wer[2];u8*brust=b+0x3955d3;int ruhe=!b[0x3955d4]&&!*(int*)(b+0x3955d8);u64*p=(u64*)(b+0x3d4590);
 if(b[0x3955d4])getragen=1;if(!ruhe)return;int neu=(p[0]!=wer[0]||p[1]!=wer[1]);int ab=getragen||(neu&&(wer[0]|wer[1]));getragen=0;wer[0]=p[0];wer[1]=p[1];
 if(ab&&an&&*brust){*brust=0;say("Reaktor abgelegt, vor dem naechsten Anlegen wieder im Waffenrad waehlen");}}
