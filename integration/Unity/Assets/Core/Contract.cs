using System;
using static System.MathF;

namespace Snooker
{
    // Match coordinates are metres on the cloth. Keeping this assembly
    // independent of the renderer lets the editor and CI run exactly the same strokes.
    public struct V2
    {
        public float x,y;
        public V2(float x,float y){this.x=x;this.y=y;}
        public static readonly V2 zero=new V2(0,0), right=new V2(1,0);
        public float sqrMagnitude=>x*x+y*y;
        public float magnitude=>Sqrt(sqrMagnitude);
        public V2 normalized=>sqrMagnitude<1e-14f?zero:this/magnitude;
        public static V2 operator +(V2 a,V2 b)=>new V2(a.x+b.x,a.y+b.y);
        public static V2 operator -(V2 a,V2 b)=>new V2(a.x-b.x,a.y-b.y);
        public static V2 operator *(V2 a,float s)=>new V2(a.x*s,a.y*s);
        public static V2 operator /(V2 a,float s)=>new V2(a.x/s,a.y/s);
        public static float Dot(V2 a,V2 b)=>a.x*b.x+a.y*b.y;
        public static float Distance(V2 a,V2 b)=>(a-b).magnitude;
        public static V2 MoveTowards(V2 a,V2 b,float d)=>(a-b).sqrMagnitude<=d*d?b:a+(b-a).normalized*d;
        public static V2 ClampMagnitude(V2 v,float limit)=>v.sqrMagnitude<=limit*limit?v:v.normalized*limit;
        public V2 Rotate(float a)=>new V2(Cos(a)*x-Sin(a)*y,Sin(a)*x+Cos(a)*y);
    }

    [Serializable] public sealed class Numbers
    {
        public int shots,model_shots,attempts,pots,balls_potted,long_attempts,long_pots,
            safety_attempts,safeties,escape_attempts,escapes,snookers_laid,fouls,foul_points,
            breaks,break_points,fifties,centuries,maximums,highest,frames_measured,
            frames_won,frames_lost,wins,losses;
        public Numbers Add(Numbers b)
        {
            if(b==null)return this;
            var n=(Numbers)MemberwiseClone();
            n.shots+=b.shots;n.model_shots+=b.model_shots;n.attempts+=b.attempts;n.pots+=b.pots;
            n.balls_potted+=b.balls_potted;n.long_attempts+=b.long_attempts;n.long_pots+=b.long_pots;
            n.safety_attempts+=b.safety_attempts;n.safeties+=b.safeties;n.escape_attempts+=b.escape_attempts;
            n.escapes+=b.escapes;n.snookers_laid+=b.snookers_laid;n.fouls+=b.fouls;n.foul_points+=b.foul_points;
            n.breaks+=b.breaks;n.break_points+=b.break_points;n.fifties+=b.fifties;n.centuries+=b.centuries;
            n.maximums+=b.maximums;n.highest=Math.Max(n.highest,b.highest);
            n.frames_measured+=b.frames_measured;n.frames_won+=b.frames_won;n.frames_lost+=b.frames_lost;
            n.wins+=b.wins;n.losses+=b.losses;return n;
        }
    }

    [Serializable] public sealed class Plan { public string name;public float[] skills; }
    [Serializable] public sealed class Player
    {
        public int id;
        public string name;
        public float[] skills;
        public Numbers[] history;
    }
    [Serializable] public sealed class Fixture
    {
        public string ticket,key,title,round;
        public bool watch,timed,promoter;
        public int target,seed,plan;
        public Player[] players;
        public Plan[] plans;
        public Position resume;
        public void Validate()
        {
            if(string.IsNullOrEmpty(ticket)||string.IsNullOrEmpty(key)||target<1||target>35||
               players?.Length!=2||players[0].id==players[1].id)throw new ArgumentException("Fixture");
            foreach(var p in players)
            {
                if(p.skills?.Length!=11||string.IsNullOrWhiteSpace(p.name))throw new ArgumentException("Lineup");
                foreach(float v in p.skills)if(!(v>0&&v<21))throw new ArgumentException("Rating");
            }
            if(resume!=null && resume.balls?.Length>0 && (resume.key!=key || resume.ticket!=ticket ||
               resume.frames?.Length!=2||resume.frames[0]>=target||resume.frames[1]>=target||
               resume.phase<0||resume.phase>7||resume.active<0||resume.active>1||resume.balls.Length!=22||
               resume.stats?.Length!=2||resume.scores?.Length!=2||resume.high_break?.Length!=2))
                throw new ArgumentException("Checkpoint");
        }
    }
    [Serializable] public sealed class Position
    {
        public string key,ticket,message;
        public int active,phase=1,current_break,shot_count,miss_sequence,seed,plan,serial;
        public int[] scores=new int[2],frames=new int[2],high_break=new int[2];
        public Numbers[] stats={new Numbers(),new Numbers()};
        public bool between_frames,cue_in_hand,free_ball_available,finished,instant;
        public float frame_seconds;
        public BallState[] balls;
        public bool response,canRestore,straight,oldHand;
        public BallState[] original;
        public int oldPhase;
    }
    public struct Stroke
    {
        public V2 direction;
        public int ball;
        public float power,follow,side,quality;
        public bool attack,escape,longShot;
    }
}
