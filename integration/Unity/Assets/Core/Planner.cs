using System;
using System.Collections.Generic;
using static System.MathF;
using static Snooker.PlanarTable;

namespace Snooker
{
    public sealed partial class Match
    {
        public float[] Skills(int side)
        {
            if(side==0 && F.plans!=null && P.plan>=0 && P.plan<F.plans.Length &&
               F.plans[P.plan].skills?.Length==11)return F.plans[P.plan].skills;
            return F.players[side].skills;
        }
        float Dice()
        {
            int s=P.seed;
            s^=s<<13;s^=(int)((uint)s>>17);s^=s<<5;P.seed=s;
            return ((uint)s&0x00ffffff)/16777216f;
        }
        float Normal()=>Dice()+Dice()+Dice()+Dice()-2;
        bool Clear(V2 a,V2 b,int skip,int skip2=-1,float margin=.00035f)
        {
            var d=b-a;
            float denom=Max(d.sqrMagnitude,1e-10f);
            float diameter=2*R+margin;
            for(int j=1;j<B.Count;j++)
            {
                if(j==skip||j==skip2||!B[j].live)continue;
                V2 r=B[j].Position-a;
                float t=Math.Clamp(V2.Dot(d,r)/denom,0,1);
                if((r-d*t).sqrMagnitude<diameter*diameter)return false;
            }
            return true;
        }
        public bool On(int i)
        {
            return i>0 && i<B.Count && B[i].live && (P.phase==0?B[i].value>1:B[i].value==P.phase);
        }
        bool Visible(V2 cue,bool edge=false)
        {
            for(int i=1;i<B.Count;i++)if(On(i))
            {
                var point=B[i].Position;
                var normal=(point-cue).normalized;
                if(!edge && Clear(cue,point-normal*(2*R),i))return true;
                if(!edge)continue;
                // The two extreme edges determine whether a non-on ball gives cover.
                bool free=true;
                for(int sign=-1;sign<=1;sign+=2)
                {
                    var path=point+new V2(normal.y,-normal.x)*(sign*1.94f*R)-cue;
                    for(int j=1;j<B.Count;j++)if(j!=i&&B[j].live&&!On(j))
                    {
                        var v=B[j].Position-cue;
                        float z=V2.Dot(v,path)/Max(path.sqrMagnitude,1e-7f);
                        if(z>0 && z<1 && (v-path*z).sqrMagnitude<4*R*R){free=false;break;}
                    }
                }
                if(free)return true;
            }
            return false;
        }
        public bool Snookered=>!Visible(B[0].Position,true);
        public Stroke FindPot(int extra=-1, int skipBall=-1)
        {
            V2 white=B[0].Position;
            var best=new Stroke{ball=-1};
            var attr=Skills(P.active);
            for(int i=1;i<B.Count;i++)
            {
                if(i==skipBall||!(On(i)||i==extra))continue;
                V2 pos=B[i].Position;
                foreach(var pocket in Table.Pockets)
                {
                    V2 to=pocket-pos;
                    V2 normal=to.normalized;
                    var contact=pos-normal*(2*R);
                    if(Abs(contact.x)>L-R||Abs(contact.y)>W-R)continue;
                    var ray=contact-white;
                    float thick=V2.Dot(normal,ray.normalized);
                    if(thick<.32f || !Clear(white,contact,i) || !Clear(pos,pocket,i)) continue;
                    float obj=to.magnitude,len=ray.magnitude;
                    float distance=obj+len;
                    float ease=thick*.47f+.58f-.128f*obj-.074f*len;
                    if(distance>2.31f)ease+=.014f*(attr[0]-14);
                    if(P.phase==0)ease+=.018f*B[i].value*(attr[8]/15);
                    float pace=Sqrt(2*Drag*len+(2*Drag*obj+.285f)/(.94f*thick*thick));
                    if(pace>4.4f)continue;
                    // Search for a cue-ball finish with a route back to the next colour or red.
                    float bestShape=-5,spin=0;
                    for(int k=-2;k<=2;k++)
                    {
                        float follow=k*.39f;
                        float speed=Sqrt(Max(0,pace*pace-2*Drag*len));
                        V2 after=(ray.normalized-normal*(.97f*thick)+normal*(follow*thick*Transfer*Exp(-Max(0,pace-speed)/Drag*.49f)))*speed;
                        V2 finish=contact+after*(after.magnitude/(2*Drag));
                        finish=FinishEstimate(contact,after);
                        float shape=-.09f*Abs(follow)-.28f*CushionRisk(finish);
                        float nearest=3;
                        for(int j=1;j<B.Count;j++)if(j!=i && B[j].live)
                        {
                            int val=B[j].value;
                            bool next=P.phase==0?val==1:P.phase==1?val>1:val==P.phase+1;
                            if(next)nearest=Min(nearest,Abs(V2.Distance(finish,B[j].Position)-.414f)+(val==7?-.18f:0));
                        }
                        shape-=nearest*.38f;

                        foreach(var hole in Table.Pockets)if((hole-finish).sqrMagnitude<.025f)shape-=1.5f;
                        if(shape>bestShape){bestShape=shape;spin=follow;}
                    }
                    ease+=bestShape*(attr[1]+attr[2]+attr[3])*.003f;
                    if(ease<=best.quality)continue;
                    best=new Stroke{direction=ray.normalized,ball=i,power=pace,follow=spin,quality=ease,attack=true,longShot=distance>2.28f};
                }
            }
            return best;
        }

        // Positional evaluation uses the same dimensions, drag and cushion loss as the
        // live table. The inexpensive estimate ranks candidates; finalists are replayed
        // on a separate PlanarTable at the full fixed timestep, never on the live state.
        static float CushionRisk(V2 p)
        {
            float gap=Min(L-R-Abs(p.x),W-R-Abs(p.y));
            return 1-Math.Clamp(gap/.16f,0,1);
        }
        static V2 FinishEstimate(V2 p,V2 v)
        {
            for(int bounce=0;bounce<5;bounce++)
            {
                float speed=v.magnitude;
                if(speed<.004f)break;
                V2 d=v/speed;
                float stop=speed*speed/(2*Drag);
                float x=Abs(d.x)<1e-6f?float.PositiveInfinity:((d.x>0?L-R:-L+R)-p.x)/d.x;
                float y=Abs(d.y)<1e-6f?float.PositiveInfinity:((d.y>0?W-R:-W+R)-p.y)/d.y;
                float wall=Max(0,Min(x,y));
                if(stop<=wall){p+=d*stop;break;}
                p+=d*wall;
                v=d*Sqrt(Max(0,speed*speed-2*Drag*wall));
                if(x<=y){v.x*=-.78f;p.x=Math.Clamp(p.x,-L+R,L-R);}
                else {v.y*=-.78f;p.y=Math.Clamp(p.y,-W+R,W-R);}
            }
            return p;
        }
        static bool Legal(BallState b,int phase)=>b.live&&(phase==0?b.value>1:b.value==phase);
        static bool LayoutClear(IList<BallState> balls,V2 a,V2 b,int skip,int ignore=-1)
        {
            V2 d=b-a;float den=Max(d.sqrMagnitude,1e-10f);
            for(int j=1;j<balls.Count;j++)
            {
                if(j==skip||j==ignore||!balls[j].live)continue;
                V2 v=balls[j].Position-a;
                float t=Math.Clamp(V2.Dot(v,d)/den,0,1);
                if((v-d*t).sqrMagnitude<(2*R+.0004f)*(2*R+.0004f))return false;
            }
            return true;
        }
        float Look(IList<BallState> balls,V2 cue,int phase,int ignore=-1)
        {
            if(phase>7)return .95f;
            float best=0;
            for(int j=1;j<balls.Count;j++)
            {
                if(j==ignore||!Legal(balls[j],phase))continue;
                V2 obj=balls[j].Position;
                foreach(var hole in Table.Pockets)
                {
                    V2 to=hole-obj, n=to.normalized, contact=obj-n*(2*R), ray=contact-cue;
                    float thick=V2.Dot(n,ray.normalized);
                    if(thick<.30f||Abs(contact.x)>L-R||Abs(contact.y)>W-R)continue;
                    float q=.47f*thick+.58f-.128f*to.magnitude-.074f*ray.magnitude;
                    // A blocked easy-looking shot is not position.
                    if(q<=best||!LayoutClear(balls,cue,contact,j,ignore)||!LayoutClear(balls,obj,hole,j,ignore))continue;
                    best=q;
                }
            }
            return Math.Clamp(best,0,1);
        }
        float Nearest(IList<BallState> balls,V2 cue,int phase)
        {
            float nearest=3.9f;
            for(int j=1;j<balls.Count;j++)if(Legal(balls[j],phase))
                nearest=Min(nearest,V2.Distance(cue,balls[j].Position));
            return nearest;
        }
        static bool FullBall(IList<BallState> balls,V2 cue,int phase)
        {
            for(int i=1;i<balls.Count;i++)if(Legal(balls[i],phase))
            {
                V2 p=balls[i].Position,n=(p-cue).normalized;
                bool clear=true;
                for(int sign=-1;sign<=1;sign+=2)
                {
                    V2 edge=p+new V2(n.y,-n.x)*(sign*1.94f*R)-cue;
                    for(int j=1;j<balls.Count;j++)if(j!=i&&balls[j].live&&!Legal(balls[j],phase))
                    {
                        V2 v=balls[j].Position-cue;
                        float t=V2.Dot(v,edge)/Max(edge.sqrMagnitude,1e-7f);
                        if(t>0&&t<1&&(v-edge*t).sqrMagnitude<4*R*R){clear=false;break;}
                    }
                    if(!clear)break;
                }
                if(clear)return true;
            }
            return false;
        }
        int OpponentPhase=>Reds>0?1:Math.Max(2,P.phase);
        float SafetyLeave(IList<BallState> balls,V2 cue,int phase,bool opening)
        {
            float danger=Look(balls,cue,phase);
            float distance=Min(2.6f,Nearest(balls,cue,phase));
            bool cover=!FullBall(balls,cue,phase);
            float baulk=phase==1?Math.Clamp((-cue.x-.25f)/1.4f,0,1):0;
            return .95f-1.10f*danger+.19f*distance+(cover?.55f:0)+
                .24f*baulk+.12f*CushionRisk(cue)+(opening?.20f*baulk:0);
        }
        static bool SpotClear(IList<BallState> balls,V2 point,int skip)
        {
            for(int i=0;i<balls.Count;i++)if(i!=skip&&balls[i].live&&
                (balls[i].Position-point).sqrMagnitude<4*R*R+.000004f)return false;
            return true;
        }
        // Mirror the referee's colour respot for look-ahead without modifying the match.
        void TrialRespot(PlanarTable trial,int i)
        {
            V2 p=Spots[i];
            if(!SpotClear(trial.Balls,p,i))
            {
                bool placed=false;
                for(int j=6;j>=1;j--)if(SpotClear(trial.Balls,Spots[j],i))
                {p=Spots[j];placed=true;break;}
                if(!placed)for(int n=1;n<5000;n++)
                {
                    V2 q=Spots[i]+V2.right*(n*.001f);
                    if(q.x>L-R)q=Spots[i]-V2.right*(n*.001f-(L-R-Spots[i].x));
                    if(Abs(q.x)<=L-R&&SpotClear(trial.Balls,q,i)){p=q;break;}
                }
            }
            trial.Balls[i].Position=p;trial.Balls[i].live=true;
        }
        bool Trial(PlanarTable trial,BallState[] snapshot,Stroke shot,bool attack,out float leave)
        {
            leave=-10;
            trial.Load(snapshot);
            if(!trial.Strike(shot.direction,shot.power,shot.follow,shot.side))return false;
            while(trial.Moving&&trial.Ticks<3200)trial.Step();
            if(trial.Moving||!trial.Balls[0].live||trial.FirstHit<1)return false;
            int first=trial.FirstHit;
            int nominated=P.phase==0?B[shot.ball].value:P.phase;
            if(Free>0?first!=Free:B[first].value!=nominated)return false;
            if(!attack)
            {
                if(trial.Sunk.Count!=0)return false;
                leave=SafetyLeave(trial.Balls,trial.Balls[0].Position,OpponentPhase,P.shot_count==0&&Reds==15);
                return true;
            }
            if(trial.Sunk.Count==0)return false;
            foreach(int i in trial.Sunk)if(i!=Free&&trial.Balls[i].value!=nominated)return false;
            if(!trial.Sunk.Contains(shot.ball))return false;
            int reds=0;
            for(int i=1;i<trial.Balls.Count;i++)if(trial.Balls[i].live&&trial.Balls[i].value==1)reds++;
            for(int i=6;i>=1;i--)if(trial.Sunk.Contains(i)&&(P.phase<=1||i==Free))TrialRespot(trial,i);
            int next=P.phase==1?0:P.phase==0?(reds>0?1:2):P.phase+1;
            V2 cue=trial.Balls[0].Position;
            float look=Look(trial.Balls,cue,next);
            leave=look-.12f*CushionRisk(cue);
            if(next<=7&&look<.05f)leave-=.20f;
            return true;
        }
        Stroke RefinePot(Stroke seed)
        {
            if(seed.ball<0)return seed;
            var trial=new PlanarTable();var snapshot=Table.Snapshot();
            var best=new Stroke{ball=-1,quality=-10};
            // Re-evaluate the intended pot at varying pace and retained spin. A second
            // object is considered if the best geometric pot has no good continuation.
            var alternate=Free>0?new Stroke{ball=-1}:FindPot(-1,seed.ball);
            var seeds=new[]{seed,alternate};
            for(int n=0;n<seeds.Length;n++)
            {
                var candidate=seeds[n];
                if(candidate.ball<0||candidate.quality<seed.quality-.20f)continue;
                float[] speeds={1f,.91f,1.14f,1.27f,.98f,1.06f};
                float[] spins={candidate.follow,-.80f,0,.78f,.42f,-.42f};
                for(int k=0;k<speeds.Length;k++)
                {
                    var shot=candidate;
                    shot.power=Math.Clamp(candidate.power*speeds[k],.18f,4.9f);
                    shot.follow=spins[k];
                    if(!Trial(trial,snapshot,shot,true,out float leave))continue;
                    float score=candidate.quality+.37f*(leave-.43f)-.025f*Abs(shot.follow)-.025f*Max(0,shot.power-2.7f);
                    if(score>best.quality){shot.quality=score;best=shot;}
                }
            }
            return best;
        }
        static void Keep(List<Stroke> candidates,Stroke shot)
        {
            // Keep a small, diverse shortlist rather than testing hundreds of near-identical cuts.
            for(int i=0;i<candidates.Count;i++)
            {
                var a=candidates[i];
                if(a.ball==shot.ball&&V2.Dot(a.direction,shot.direction)>.9997f&&Abs(a.power-shot.power)<.36f)
                {
                    if(a.quality>=shot.quality)return;
                    candidates.RemoveAt(i);break;
                }
            }
            int at=candidates.FindIndex(a=>a.quality<shot.quality);
            if(at<0)at=candidates.Count;
            candidates.Insert(at,shot);
            if(candidates.Count>10)candidates.RemoveAt(10);
        }
        Stroke TacticalSafety(bool opening)
        {
            V2 cue=B[0].Position;
            int phase=OpponentPhase;
            var candidates=new List<Stroke>();
            bool blocked=Snookered;
            float[] energies={.10f,.55f,1.45f,3.0f,5.3f};
            for(int i=1;i<B.Count;i++)if(Free>0?i==Free:On(i))
            {
                V2 pos=B[i].Position,to=(pos-cue).normalized;
                for(int k=-5;k<=5;k++)
                {
                    float cut=k*.187f;
                    V2 n=to*Sqrt(1-cut*cut)+new V2(to.y,-to.x)*cut;
                    V2 contact=pos-n*(2*R),ray=contact-cue;
                    if(!Clear(cue,contact,i)||Abs(contact.x)>L-R||Abs(contact.y)>W-R)continue;
                    V2 direction=ray.normalized;float thick=V2.Dot(direction,n);
                    for(int p=0;p<5;p++)for(int f=0;f<3;f++)
                    {
                        float energy=energies[p];
                        float follow=(f-1)*.72f;
                        float power=Sqrt(2*Drag*ray.magnitude+energy);
                        float speed=Sqrt(energy);
                        V2 v=(direction-n*(.97f*thick)+n*(follow*thick*Transfer*Exp(-Max(0,power-speed)/Drag*.49f)))*speed;
                        V2 finish=FinishEstimate(contact,v);
                        float risk=0;
                        foreach(var hole in Table.Pockets)if((hole-finish).sqrMagnitude<.012f)risk+=2;
                        // Cheap separation/baulk/cover estimate, followed by full simulation.
                        float score=.24f*Min(2.6f,Nearest(B,finish,phase))+
                            (phase==1?.36f*Math.Clamp((-finish.x-.2f)/1.4f,0,1):0)+
                            (!FullBall(B,finish,phase)?.42f:0)+.10f*CushionRisk(finish)-
                            .14f*energy*thick*thick-risk+(opening?.15f*Abs(pos.y):0);
                        Keep(candidates,new Stroke{ball=i,direction=direction,power=power,follow=follow,
                            quality=score,attack=false,escape=blocked});
                    }
                }
            }
            var trial=new PlanarTable();var snapshot=Table.Snapshot();
            var best=new Stroke{ball=-1,quality=-10};
            foreach(var candidate in candidates)
            {
                if(!Trial(trial,snapshot,candidate,false,out float leave))continue;
                if(leave>best.quality){best=candidate;best.quality=leave;}
            }
            return best;
        }
        Stroke Contain(bool opening)
        {
            var cue=B[0].Position;
            var best=new Stroke{quality=-100,ball=-1,escape=Snookered};
            for(int i=1;i<B.Count;i++)if(On(i))
            {
                var pos=B[i].Position;
                var to=(pos-cue).normalized;
                for(int k=-4;k<=4;k++)
                {
                    float cut=k*.219f;
                    var hit=pos-(to*Sqrt(1-cut*cut)+new V2(to.y,-to.x)*cut)*(2*R);
                    if(!Clear(cue,hit,i)||Abs(hit.x)>L-R||Abs(hit.y)>W-R)continue;
                    var d=hit-cue;
                    float safe=.52f*Abs(cut)+.174f*pos.x-.1f*d.magnitude;
                    if(opening)safe+=3*Abs(pos.y)-.32f*Sign(pos.y)*Sign(cue.y);
                    if(safe<=best.quality)continue;
                    best.direction=d.normalized;best.ball=i;best.quality=safe;
                    best.power=Sqrt(2*Drag*d.magnitude+(opening?4.7f:1.55f));
                    best.follow=opening ? .31f:-.168f;
                    best.side=-.44f*Sign(cut);
                }
            }
            if(best.ball>=0)return best;
            // Reflect the object centre across each cushion. Reject routes blocked
            // before or after impact, including rays entering the pocket mouths.
            for(int i=1;i<B.Count;i++)if(On(i))
            {
                var p=B[i].Position;
                for(int k=0;k<4;k++)
                {
                    V2 n=k<2?V2.right:new V2(0,1);
                    float wall=(k%2==0?1:-1)*((k<2?L:W)-R);
                    var mirrored=p+n*(2*(wall-V2.Dot(p,n)));
                    var v=mirrored-cue;
                    if(Abs(V2.Dot(v,n))<.001f)continue;
                    float ratio=(wall-V2.Dot(cue,n))/V2.Dot(v,n);
                    if(ratio<=0||ratio>=1)continue;
                    var bank=cue+v*ratio;
                    if(!Clear(cue,bank,-1)||!Clear(bank,p,i))continue;
                    bool pit=false;
                    foreach(var hole in Table.Pockets)if((bank-hole).magnitude<Pocket*1.41f)pit=true;
                    if(pit||-v.magnitude<=best.quality)continue;
                    float correction=(1-ratio)*(1-.78f);
                    var delta=bank-cue;
                    best.direction=(delta+(n*V2.Dot(delta,n)-delta)*correction).normalized;
                    best.ball=i;best.power=Sqrt(1.48f+1.6f*v.magnitude);
                    best.quality=-v.magnitude;best.escape=true;
                }
            }
            if(best.ball<0)for(int i=1;i<B.Count;i++)if(On(i))
            {
                best.direction=(B[i].Position-cue).normalized;best.ball=i;best.power=2.28f;best.escape=true;break;
            }
            return best;
        }
        public Stroke PlanShot(bool playSafe=false,bool execute=false)
        {
            float[] a=Skills(P.active);
            Stroke pot=FindPot(Free);
            if(P.free_ball_available && Free<0 && execute)
            {
                for(int j=1;j<B.Count;j++)if(B[j].live&&!On(j))
                {
                    Stroke option=FindPot(j);
                    if(option.ball==j && option.quality>pot.quality+.06f){Free=j;pot=option;}
                }
            }
            bool open=P.shot_count==0 && Reds==15;
            int lead=P.scores[P.active]-P.scores[1-P.active];
            bool needSnookers=lead< -Remaining&&P.phase<7;
            // No late-frame switch to indiscriminate attacking. Better tacticians
            // protect a lead and prefer a real safety to a speculative long pot.
            float threshold=.77f-.005f*a[8]-.004f*a[4]+(lead>25?.035f:0)-(P.current_break>0?.065f:0);
            if(P.shot_count>90)threshold-=.06f;
            if(!open&&!playSafe&&!needSnookers&&pot.ball>0)pot=RefinePot(pot);
            bool considerSafety=playSafe||open||needSnookers||pot.ball<0||pot.quality<threshold;
            Stroke s=pot;
            if(considerSafety)
            {
                var safety=TacticalSafety(open);
                if(safety.ball>=0 && (playSafe||open||needSnookers||pot.ball<0||safety.quality>.62f))s=safety;
                else if(pot.ball<0||playSafe||open)s=Contain(open);
            }
            if(Free>=0 && s.ball!=Free)Free=-1;
            if(s.ball<0)return s;
            if(execute)
            {
                float stroke=(a[4]*2+a[6]+a[3]+(s.escape?a[7]:s.longShot?a[0]:P.phase>1?a[10]:a[1])*3)/7;
                float miss=Max(.00067f,.0123f-.000581f*stroke);
                s.direction=s.direction.Rotate(Normal()*miss*(s.escape?2.36f:1));
                // Leave quality must survive execution: skilled cueists have finer pace and spin control.
                s.power*=1+Normal()*(.043f-.0018f*a[2]);
                s.follow=Math.Clamp(s.follow+Normal()*(.123f-.0051f*a[5]),-.93f,.93f);
            }
            return s;
        }
    }
}
