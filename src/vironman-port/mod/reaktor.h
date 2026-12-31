// Emre 30.12.: N soll nur mit im Waffenrad gewaehltem Reaktor gehen. Das Original laesst ihn nach dem ersten Waehlen fuer immer auf der Brust.
// Hier kommt er wieder ab, sobald der Anzug abgelegt ist oder Stand bzw. Figur gewechselt wurde.
// A_REAKTOR Reaktor auf der Brust, A_ANZUG Anzug an, A_UEBERGANG (1 kommt, -1 geht), A_FIGUR (16 Byte)
static void reaktor(u8*b,int an){static int getragen;static u64 wer[2];u8*brust=b+A_REAKTOR;int ruhe=!b[A_ANZUG]&&!*(int*)(b+A_UEBERGANG);u64*p=(u64*)(b+A_FIGUR);
 if(b[A_ANZUG])getragen=1;if(!ruhe)return;int neu=(p[0]!=wer[0]||p[1]!=wer[1]);int ab=getragen||(neu&&(wer[0]|wer[1]));getragen=0;wer[0]=p[0];wer[1]=p[1];
 if(ab&&an&&*brust){*brust=0;say("Reaktor abgelegt, vor dem naechsten Anlegen wieder im Waffenrad waehlen");}}
