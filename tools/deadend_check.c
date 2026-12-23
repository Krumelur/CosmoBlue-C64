/* search part of tools/deadend_check.py */
static St*T; static u64 M,CNT; static u32*Q; static int half[NA];
static u64 hsh(u64 o,u32 f){u64 h=(o^((u64)f<<37|f))*0x9E3779B97F4A7C15ull;h^=h>>29;h*=0xBF58476D1CE4E5B9ull;return h^(h>>32);}
static u64 find(u64 o,u32 f){u64 i=hsh(o,f)&M;while(T[i].g&&(T[i].o!=o||T[i].f!=f))i=(i+1)&M;return i;}
static void show(u64 o,u32 f){printf("   bar %d:",held(o));for(int i=0;i<NI;i++)if((o>>2*i&3)==1)printf(" %s",IN[i]);printf(" | gone:");for(int i=0;i<NI;i++)if((o>>2*i&3)==2)printf(" %s",IN[i]);
 printf(" | flags:");for(int i=0;i<NF;i++)if(f>>i&1)printf(" %s",FNm[i]);printf(" | loc %d vars %llx\n",(int)(o>>LP&15),(o>>2*NI&((1ull<<(LP-2*NI))-1)));}
static void report(int tele){u64 n=0;
#define WHICH(f) (tele?TELE(f):DOOR(f)&&!TELE(f))
 for(u64 i=0;i<CNT;i++)n+=WHICH(T[Q[i]].f);
 u64 Oa=~0ull,Oo=0;u32 Fa=~0u,Fo=0;for(u64 i=0;i<CNT;i++)if(WHICH(T[Q[i]].f)){Oa&=T[Q[i]].o;Oo|=T[Q[i]].o;Fa&=T[Q[i]].f;Fo|=T[Q[i]].f;}
 printf("%s, %llu states\n  always set:",tele?"at the teleport":"security lock open",n);for(int i=0;i<NF;i++)if(Fa>>i&1)printf(" %s",FNm[i]);printf("\n  sometimes:");for(int i=0;i<NF;i++)if((Fo&~Fa)>>i&1)printf(" %s",FNm[i]);printf("\n  never:");for(int i=0;i<NF;i++)if(!(Fo>>i&1))printf(" %s",FNm[i]);puts("");
 for(int i=0;i<NI;i++){int se=0;for(u64 k=0;k<CNT;k++)if(WHICH(T[Q[k]].f))se|=1<<(T[Q[k]].o>>2*i&3);printf("  %-24s%s%s%s\n",IN[i],se&1?" in-its-room":"",se&2?" in-the-bar":"",se&4?" gone":"");}
 printf("  variables always %llx, sometimes also %llx\n",Oa>>2*NI&((1ull<<(LP-2*NI))-1),(Oo&~Oa)>>2*NI&((1ull<<(LP-2*NI))-1));}
int main(){int B=28;M=(1ull<<B)-1;T=calloc(M+1,sizeof(St));Q=malloc(sizeof(u32)*(u64)(0.8*(M+1)));u64 h=0;St S[200];int dum[NA];
 for(int i=0;i<4;i++){u64 k=find(START[i].o,START[i].f);T[k]=START[i];T[k].g=1;Q[CNT++]=k;}
 int most=0;u64 mo=0;u32 mf=0;
 while(h<CNT){St s=T[Q[h++]];if(held(s.o)>most){most=held(s.o);mo=s.o;mf=s.f;}
  int n=next(s.o,s.f,S,half);for(int i=0;i<n;i++){u64 k=find(S[i].o,S[i].f);if(!T[k].g){T[k]=S[i];T[k].g=1;Q[CNT++]=k;if(CNT>0.79*(M+1)){puts("table full");return 2;}}}
  if(h%20000000==0){fprintf(stderr,"%llu / %llu\n",h,CNT);}}
 printf("bar of %d: %llu states, most items at once %d\n",CAP,CNT,most);show(mo,mf);
 u64 good=0,last=~0ull;for(u64 i=0;i<CNT;i++)if(TELE(T[Q[i]].f)){T[Q[i]].g=2;good++;}
 printf("%llu states at the teleport\n",good);
 while(good!=last){last=good;for(u64 i=CNT;i-->0;){St*s=&T[Q[i]];if(s->g==2)continue;int n=next(s->o,s->f,S,dum);for(int j=0;j<n;j++)if(T[find(S[j].o,S[j].f)].g==2){s->g=2;good++;break;}}}
 printf("the Moon is out of reach from %llu states\n",CNT-good);int c=0;for(u64 i=0;i<CNT&&c<5;i++)if(T[Q[i]].g!=2){show(T[Q[i]].o,T[Q[i]].f);c++;}
 for(int i=0;i<NA;i++)if(half[i])printf("half change with a full bar: %s %d\n",AN[i],half[i]);
 report(0);report(1);return CNT!=good;}
