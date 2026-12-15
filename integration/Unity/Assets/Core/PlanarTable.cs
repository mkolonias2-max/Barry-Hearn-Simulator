using System;
using System.Collections.Generic;
using static System.MathF;

namespace Snooker
{
    // Same units, impulse, drag, pockets and fixed-step rate as table_sim.gd.
    // Unity renders the table; a planar solver avoids nondeterministic rigidbody bounce.
    [Serializable] public sealed class BallState
    {
        public int value;
        public float x, y;
        public bool live = true;
        [NonSerialized] public V2 velocity;
        public V2 Position { get => new V2(x,y); set { x=value.x; y=value.y; } }
        public BallState Copy() => new BallState { value=value,x=x,y=y,live=live,velocity=velocity };
    }
    [Serializable] public sealed class StrokeRequest
    {
        public int schema=1;
        public string matchId, strokeId;
        public BallState[] balls;
        public float aimX, aimY, power, follow, english;
    }
    [Serializable] public sealed class StrokeResult
    {
        public int schema=1;
        public string matchId, strokeId;
        public BallState[] balls;
        public int firstHit=-1;
        public int[] sunk;
        public int ticks;
    }
    public sealed class PlanarTable
    {
        public const float L=1.785f,W=.89f,R=.02625f,Dt=1f/240f,Drag=.49f,Pocket=.058f,Transfer=.74f;
        public Action<int,V2,float> Contact;
        public readonly List<BallState> Balls=new List<BallState>();
        public readonly List<int> Sunk=new List<int>();
        public readonly V2[] Pockets={new V2(-L,-W),new V2(-L,W),new V2(0,-W),new V2(0,W),new V2(L,-W),new V2(L,W)};
        public int FirstHit {get;private set;}=-1;
        public bool Moving {get;private set;}
        public int Ticks {get;private set;}
        float spin, english;
        V2[] prior;
        public BallState[] Snapshot() => Balls.ConvertAll(b=>b.Copy()).ToArray();
        public void Rack()
        {
            Balls.Clear();
            Add(0,-1.26f,.185f);
            Add(2,-1.05f,.29f);Add(3,-1.05f,-.29f);Add(4,-1.05f,0);Add(5,0,0);Add(6,.89f,0);Add(7,1.46f,0);
            for(int row=0;row<5;row++)
                for(int col=0;col<=row;col++) Add(1,.965f+row*R*1.76f,(col-row*.5f)*R*2.02f);
            Reset();
        }
        public void Load(BallState[] states)
        {
            if(states==null||states.Length<1||states.Length>22||states[0].value!=0||!states[0].live) throw new ArgumentException("Invalid settled table");
            Balls.Clear();
            foreach(var b in states) {
                if(b==null||b.value<0||b.value>7||float.IsNaN(b.x)||float.IsNaN(b.y)||Abs(b.x)>L+.1f||Abs(b.y)>W+.1f) throw new ArgumentException("Invalid ball");
                var copy=b.Copy();copy.velocity=V2.zero;Balls.Add(copy);
            }
            Reset();
        }
        void Add(int v,float x,float y)=>Balls.Add(new BallState {value=v,x=x,y=y});
        void Reset(){Moving=false;FirstHit=-1;Sunk.Clear();Ticks=0;spin=english=0;prior=new V2[Balls.Count];}
        public bool Strike(V2 direction,float power,float follow,float side)
        {
            if(Moving||Balls.Count==0||!Balls[0].live||direction.sqrMagnitude<.000001f||power<=0||power>5.5f||float.IsNaN(power)) return false;
            FirstHit=-1;Sunk.Clear();Ticks=0;spin=Math.Clamp(follow,-1,1);english=Math.Clamp(side,-1,1);
            Balls[0].velocity=direction.normalized*power;Moving=true;return true;
        }
        V2 Rebound(V2 incoming,V2 reflected,V2 outward)
        {
            float impact=Max(0,V2.Dot(incoming,outward));
            if(impact<=0)return reflected;
            var tangent=new V2(-outward.y,outward.x);
            var result=reflected+tangent*english*impact*.26f;english*=.64f;
            return V2.ClampMagnitude(result,incoming.magnitude);
        }
        public void Step()
        {
            if(!Moving)return;
            Ticks++;
            for(int i=0;i<Balls.Count;i++)prior[i]=Balls[i].Position;
            for(int i=0;i<Balls.Count;i++){
                var b=Balls[i];if(!b.live)continue;
                b.Position+=b.velocity*Dt;b.velocity=V2.MoveTowards(b.velocity,V2.zero,Drag*Dt);
                foreach(var pocket in Pockets)if(V2.Distance(b.Position,pocket)<Pocket){Contact?.Invoke(2,pocket,b.velocity.magnitude);b.live=false;b.velocity=V2.zero;Sunk.Add(i);break;}
                if(!b.live)continue;
                var p=b.Position;
                if(Abs(p.x)>L-R){
                    b.x=Sign(p.x)*(L-R);var incoming=b.velocity;if(Abs(b.velocity.x)>.025f)Contact?.Invoke(1,p,Abs(b.velocity.x));b.velocity.x*=-.78f;
                    if(i==0&&Abs(english)>.0001f)b.velocity=Rebound(incoming,b.velocity,new V2(Sign(p.x),0));
                }
                if(Abs(p.y)>W-R){
                    b.y=Sign(p.y)*(W-R);var incoming=b.velocity;if(Abs(b.velocity.y)>.025f)Contact?.Invoke(1,p,Abs(b.velocity.y));b.velocity.y*=-.78f;
                    if(i==0&&Abs(english)>.0001f)b.velocity=Rebound(incoming,b.velocity,new V2(0,Sign(p.y)));
                }
            }
            for(int i=0;i<Balls.Count;i++)for(int j=i+1;j<Balls.Count;j++){
                var a=Balls[i];var b=Balls[j];if(!a.live||!b.live||(a.velocity.sqrMagnitude<1e-10f&&b.velocity.sqrMagnitude<1e-10f))continue;
                var d=b.Position-a.Position;float dist=d.magnitude;if(dist>=2*R)continue;
                var n=dist>.00001f?d/dist:V2.right;
                var old=prior[j]-prior[i];var travel=d-old;float aa=travel.sqrMagnitude;
                if(aa>1e-11f&&old.magnitude>=2*R){
                    float bb=2*V2.Dot(old,travel),cc=old.sqrMagnitude-4*R*R,disc=bb*bb-4*aa*cc;
                    if(disc>=0){float contact=(-bb-Sqrt(disc))/(2*aa);if(contact>=0&&contact<=1)n=(old+travel*contact).normalized;}
                }
                var correction=n*(2*R-dist+.00001f)*.5f;a.Position-=correction;b.Position+=correction;
                float rel=V2.Dot(a.velocity-b.velocity,n);if(rel<=0)continue;
                if(rel>.038f)Contact?.Invoke(0,a.Position+n*R,rel);
                var impulse=n*rel*.97f;a.velocity-=impulse;b.velocity+=impulse;
                if(i==0&&FirstHit<0)
                {
                    FirstHit=j;
                    // Extend stun into follow or draw, attenuating retained spin over travel time.
                    float kept=spin*Transfer*Exp(-Ticks*Dt*.49f);
                    a.velocity+=n*rel*kept;
                    float sideways=english*.016f*rel;
                    var tangent=new V2(-n.y,n.x)*sideways;
                    b.velocity+=tangent;a.velocity-=tangent;
                    spin=0;
                }
            }
            Moving=false;
            foreach(var b in Balls)if(b.live&&b.velocity.magnitude>.004f){Moving=true;break;}
            if(!Moving){foreach(var b in Balls)b.velocity=V2.zero;english=0;}
            else english=Sign(english)*Max(0,Abs(english)-.12f*Dt);
        }
        public StrokeResult Result(string matchId,string strokeId)
        {
            if(Moving)throw new InvalidOperationException("Stroke is not settled");
            return new StrokeResult{matchId=matchId,strokeId=strokeId,balls=Balls.ConvertAll(b=>b.Copy()).ToArray(),firstHit=FirstHit,sunk=Sunk.ToArray(),ticks=Ticks};
        }
        public static StrokeResult Resolve(StrokeRequest r)
        {
            if(r==null||r.schema!=1||string.IsNullOrEmpty(r.matchId)||string.IsNullOrEmpty(r.strokeId))throw new ArgumentException("Invalid stroke envelope");
            var table=new PlanarTable();table.Load(r.balls);
            if(!table.Strike(new V2(r.aimX,r.aimY),r.power,r.follow,r.english))throw new ArgumentException("Invalid stroke");
            while(table.Moving&&table.Ticks<20000)table.Step();
            return table.Result(r.matchId,r.strokeId);
        }
        static float Circle(V2 origin,V2 d,V2 centre,float radius)
        {
            var o=centre-origin;float along=V2.Dot(o,d),perp=o.sqrMagnitude-along*along;
            if(along<0||perp>radius*radius)return float.PositiveInfinity;
            return Max(0,along-Sqrt(Max(0,radius*radius-perp)));
        }
        float Boundary(V2 o,V2 d,float power)
        {
            float limit=power*power/(2*Drag);
            if(Abs(d.x)>.000001f)limit=Min(limit,((d.x>0?L-R:-L+R)-o.x)/d.x);
            if(Abs(d.y)>.000001f)limit=Min(limit,((d.y>0?W-R:-W+R)-o.y)/d.y);
            foreach(var p in Pockets)limit=Min(limit,Circle(o,d,p,Pocket));return Max(0,limit);
        }
        public struct Preview { public V2 start,contact,objectStart,objectEnd,whiteEnd; public int target; }
        public Preview Aim(V2 direction,float pace,float follow,float side=0)
        {
            var d=direction.normalized;var o=Balls[0].Position;float distance=Boundary(o,d,pace);int target=-1;
            for(int i=1;i<Balls.Count;i++)if(Balls[i].live){float h=Circle(o,d,Balls[i].Position,2*R);if(h<distance){distance=h;target=i;}}
            var p=new Preview{start=o,contact=o+d*distance,target=target};
            if(target<0)return p;
            p.objectStart=Balls[target].Position;
            var normal=(p.objectStart-p.contact).normalized;float arrival=Sqrt(Max(0,pace*pace-2*Drag*distance));
            float ns=arrival*Max(0,V2.Dot(d,normal)),impact=ns*.97f;
            float objectLength=Boundary(p.objectStart,normal,impact);
            float flight=Max(0,pace-arrival)/Drag;
            var tangent=new V2(-normal.y,normal.x)*(side*.016f*ns);
            var white=d*arrival-normal*impact+normal*ns*Math.Clamp(follow,-1,1)*Transfer*Exp(-flight*.49f)-tangent;
            normal=(normal*impact+tangent).normalized;
            float whiteLength=Boundary(p.contact,white.normalized,white.magnitude);
            for(int i=1;i<Balls.Count;i++)if(i!=target&&Balls[i].live){
                objectLength=Min(objectLength,Circle(p.objectStart,normal,Balls[i].Position,2*R));
                whiteLength=Min(whiteLength,Circle(p.contact,white.normalized,Balls[i].Position,2*R));
            }
            p.objectEnd=p.objectStart+normal*objectLength;p.whiteEnd=p.contact+white.normalized*whiteLength;return p;
        }
    }
}
