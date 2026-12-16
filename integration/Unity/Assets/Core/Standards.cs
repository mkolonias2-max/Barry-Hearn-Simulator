using System;
using static System.Math;

namespace Snooker
{
    // Same test vectors run inside the cloud Unity editor and in a .NET job.
    public static class Standards
    {
        public static Fixture Sample(int target,bool promoter=false)
        {
            var f=new Fixture{ticket="0123456789abcdef0123456789abcdef",key="practice",title="Championship",
                round="Final",target=target,promoter=promoter,seed=310397,players=new Player[2],plans=Array.Empty<Plan>()};
            for(int i=0;i<2;i++)
                f.players[i]=new Player{id=i,name=i==0?"Vale":"Carter",history=new Numbers[3],
                    skills=new float[]{16,18,16,16,17,14,16,16,17,15,17}};
            return f;
        }
        static void Check(bool v,string msg){if(!v)throw new Exception("Table regression: "+msg);}
        static void Play(Match m,Stroke shot)
        {
            Check(m.Start(shot),"stroke failed to start");
            while(m.Table.Moving&&m.Table.Ticks<16000)m.Step();
            Check(!m.Table.Moving,"unsettled stroke");
        }
        public static string Verify()
        {
            var f=Sample(18);
            var m=new Match(f);
            Check(m.B.Count==22&&m.Reds==15&&m.Remaining==147,"rack");
            Check(!m.PlaceWhite(V2.right)&&!m.PlaceWhite(new V2(-1.28f,.19f))&&m.PlaceWhite(new V2(-1.26f,.185f)),"D");
            m.B[7].Position=new V2(-.42f,.185f); // A clear line is required for the three-miss penalty.
            var miss=new Stroke{direction=new V2(0,1),ball=7,power=.23f};
            m.ManualSide=1;
            for(int j=0;j<3;j++)
            {
                Play(m,miss);Check(m.P.straight,"unobstructed red");
                if(j<2)
                {
                    Check(m.P.response&&m.P.canRestore,"foul and miss");
                    m.Respond(2);Check(m.P.scores[1]==4*(j+1)&&m.P.active==0,"replacement");
                }
            }
            Check(m.P.frames[1]==1,"third miss");
            m=new Match(Sample(2));
            for(int i=1;i<22;i++)m.B[i].live=i==7||i==6;
            m.B[0].Position=new V2(0,-.367f);m.B[7].Position=new V2(0,.39f);
            var pot=new Stroke{direction=new V2(0,1),power=1.56f,ball=7,attack=true};
            Check(m.Table.Aim(pot.direction,pot.power,0).target==7,"guide");
            Play(m,pot);Check(m.P.scores[0]==1&&m.P.phase==0&&m.P.current_break==1,"pot");
            m.B[0].Position=new V2(0,-.38f);m.B[6].Position=new V2(0,.39f);
            pot.ball=6;Play(m,pot);
            Check(m.P.scores[0]==8&&m.P.phase==2&&m.B[6].live,"colour respot");
            m=new Match(Sample(1));m.P.phase=7;m.P.scores[1]=7;
            for(int i=1;i<22;i++)m.B[i].live=i==6;
            m.B[0].Position=new V2(0,-.36f);m.B[6].Position=new V2(0,.42f);
            Play(m,pot);
            Check(m.P.scores[0]==7&&!m.P.finished&&m.P.cue_in_hand&&m.B[6].live,"level black");
            var tie=m.Save();
            var replay=Sample(1);replay.resume=tie;
            var recovered=new Match(replay);
            Check(recovered.P.phase==7&&recovered.B.Count==22&&recovered.P.cue_in_hand,"recovery");
            m=new Match(f);m.FastForward(false);
            Check(m.P.frames[0]+m.P.frames[1]==1&&!m.P.finished,"instant frame");
            m.FastForward(true);
            Check(m.P.finished&&Max(m.P.frames[0],m.P.frames[1])==18&&m.P.stats[1].model_shots>0,"best of 35");
            // An unobstructed pot with a reachable colour must remain an attacking shot.
            var tactical=new Match(Sample(3));
            for(int i=1;i<22;i++)tactical.B[i].live=i==7||i==6;
            tactical.B[0].Position=new V2(0,-.367f);
            tactical.B[7].Position=new V2(0,.39f);
            tactical.B[6].Position=new V2(.62f,.12f);
            var position=tactical.Table.Snapshot();
            int seed=tactical.P.seed;
            var positional=tactical.PlanShot(false,false);
            Check(positional.attack&&positional.ball==7,"positional pot selection");
            Check(tactical.P.seed==seed&&tactical.B[0].Position.x==position[0].x&&
                tactical.B[0].Position.y==position[0].y&&!tactical.Table.Moving,"lookahead preserves live state");
            Play(tactical,positional);
            Check(tactical.LastPoints==1&&tactical.LastFoul==0&&tactical.B[0].live,"positional pot execution");
            Check(tactical.FindPot().quality>0,"position on a colour");
            tactical=new Match(Sample(3));
            var safety=tactical.PlanShot(true,false);
            Check(!safety.attack&&safety.ball>0,"opening safety selection");
            Play(tactical,safety);
            Check(tactical.LastFoul==0&&tactical.LastPoints==0&&tactical.P.active==1,"legal safety ends visit");
            var cpu=new Match(Sample(3));int shots=0;
            while(!cpu.EndedFrame && shots<125)
            {
                var shot=cpu.PlanShot(false,true);
                Play(cpu,shot);shots++;
            }
            Check(cpu.P.stats[0].shots+cpu.P.stats[1].shots==shots&&cpu.P.shot_count==shots,"stroke totals");
            return "rack, D, misses, respots, checkpoint, best of 35 and "+shots+" live AI shots. Score "+
                cpu.P.scores[0]+" to "+cpu.P.scores[1]+", "+(cpu.P.stats[0].pots+cpu.P.stats[1].pots)+" pots";
        }
    }
}
