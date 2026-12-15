using System;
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
        public Stroke FindPot(int extra=-1)
        {
            V2 white=B[0].Position;
            var best=new Stroke{ball=-1};
            var attr=Skills(P.active);
            for(int i=1;i<B.Count;i++)
            {
                if(!(On(i)||i==extra))continue;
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
                        float follow=k*.21f;
                        float speed=Sqrt(Max(0,pace*pace-2*Drag*len));
                        V2 after=(ray.normalized-normal*(.97f*thick)+normal*(follow*thick*Transfer))*speed;
                        V2 finish=contact+after*(after.magnitude/(2*Drag));
                        if(Abs(finish.x)>L)finish=new V2(Sign(finish.x)*(2*L-Abs(finish.x)),finish.y);
                        if(Abs(finish.y)>W)finish=new V2(finish.x,Sign(finish.y)*(2*W-Abs(finish.y)));
                        float shape=-.17f*Abs(finish.y)-.09f*Abs(follow);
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
            float threshold=P.shot_count>64 ? 0f : .512f-.008f*a[8]-.004f*a[4];
            bool open=P.shot_count==0 && Reds==15;
            var s=playSafe||open||pot.ball<0||pot.quality<threshold?Contain(open):pot;
            if(Free>=0 && s.ball!=Free)Free=-1;
            if(s.ball<0)return s;
            if(execute)
            {
                float stroke=(a[4]*2+a[6]+a[3]+(s.escape?a[7]:s.longShot?a[0]:P.phase>1?a[10]:a[1])*3)/7;
                float miss=Max(.00067f,.0123f-.000581f*stroke);
                s.direction=s.direction.Rotate(Normal()*miss*(s.escape?2.36f:1));
                s.power*=1+Normal()*(.069f-.0028f*a[2]);
                s.follow=Math.Clamp(s.follow+Normal()*(.194f-.0081f*a[5]),-.93f,.93f);
            }
            return s;
        }
    }
}
