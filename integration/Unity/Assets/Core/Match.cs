using System;
using System.Collections.Generic;
using static System.Math;
using static Snooker.PlanarTable;

namespace Snooker
{
    public sealed partial class Match
    {
        public readonly Fixture F;
        public readonly PlanarTable Table=new PlanarTable();
        public Position P {get;private set;}
        public List<BallState> B=>Table.Balls;
        public int Free=-1;
        public int ManualSide=-1;
        public Stroke Last;
        public int LastPoints,LastFoul;
        public bool EndedFrame=>P.between_frames||P.finished;
        public int Reds {get{int n=0;for(int i=1;i<B.Count;i++)if(B[i].live&&B[i].value==1)n++;return n;}}
        public int Remaining=>P.phase==0?Reds*8+34:P.phase==1?Reds*8+27:28-P.phase*(P.phase-1)/2;
        public int Needed=>Max(0,(int)Ceiling((Abs(P.scores[0]-P.scores[1])-Remaining)/(double)Max(4,P.phase)));
        public string Name(int s)=>F.players[s].name;
        public static readonly string[] Names={"Colour","Red","Yellow","Green","Brown","Blue","Pink","Black"};
        static readonly V2[] Spots={new V2(-1.26f,.185f),new V2(-1.05f,.29f),new V2(-1.05f,-.29f),new V2(-1.05f,0),
                                     new V2(0,0),new V2(.89f,0),new V2(1.46f,0)};
        int nominated,oldPoints;
        bool beforeHand;
        public Match(Fixture f)
        {
            F=f;f.Validate();
            if(f.resume!=null&&f.resume.balls?.Length==22)
            {
                P=f.resume;
                if(P.between_frames&&!P.balls[0].live){P.balls[0].live=true;P.balls[0].Position=Spots[0];}
                Table.Load(P.balls);
                if(P.response && P.canRestore && P.original?.Length!=22)P.canRestore=false;
                beforeHand=P.oldHand;
            }
            else
            {
                P=new Position{ticket=f.ticket,key=f.key,plan=f.plan,seed=f.seed};
                BeginFrame();
            }
            if(P.seed==0)P.seed=420471;
        }

        public void BeginFrame()
        {
            if(P.finished||Table.Moving)return;
            Table.Rack();P.phase=1;P.between_frames=false;P.response=false;
            P.active=(P.frames[0]+P.frames[1])%2;
            P.shot_count=P.current_break=P.miss_sequence=P.scores[0]=P.scores[1]=0;
            P.frame_seconds=0;P.cue_in_hand=true;Free=-1;P.free_ball_available=false;
            P.original=null;P.message=Name(P.active)+" to break";LastPoints=LastFoul=0;
        }
        public Position Save()
        {
            if(Table.Moving)throw new InvalidOperationException("Checkpoint during stroke");
            P.balls=Table.Snapshot();
            P.serial++;
            return P;
        }

        public bool FreePlace(V2 q,int skip)
        {
            if(Abs(q.x)>L-R||Abs(q.y)>W-R)return false;
            for(int i=0;i<B.Count;i++)if(i!=skip&&B[i].live&&(B[i].Position-q).sqrMagnitude<4*R*R+.000004f)return false;
            return true;
        }
        public bool PlaceWhite(V2 q)
        {
            if(!P.cue_in_hand||Table.Moving||q.x> -1.05f||(q-Spots[3]).magnitude>.292f||!FreePlace(q,0))return false;
            B[0].Position=q;B[0].velocity=V2.zero;B[0].live=true;return true;
        }
        bool InHand()
        {
            P.cue_in_hand=true;
            V2 choice=Spots[0];
            float best=-10;
            bool available=false;
            for(int i=0;i<6;i++)for(int j=-5;j<=5;j++)
            {
                var q=new V2(-1.05f-.052f*i,.055f*j);
                if(!PlaceWhite(q))continue;
                bool clear=Visible(q,true);available|=clear;
                float score=FindPot().quality+(clear?2:0);
                if(score>best){choice=q;best=score;}
            }
            PlaceWhite(choice);return !available;
        }
        void Respot(int i)
        {
            V2 spot=Spots[i];
            if(!FreePlace(spot,i))
            {
                bool placed=false;
                for(int j=6;j>=1;j--)if(FreePlace(Spots[j],i)){spot=Spots[j];placed=true;break;}
                if(!placed)
                {
                    for(int step=1;step<5000;step++)
                    {
                        var q=spot+V2.right*(step*.001f);
                        if(q.x>L-R)q=spot-V2.right*((step*.001f)-(L-R-spot.x));
                        if(FreePlace(q,i)){spot=q;break;}
                    }
                }
            }
            B[i].Position=spot;B[i].velocity=V2.zero;B[i].live=true;
        }
        public bool Start(Stroke shot)
        {
            if(P.finished||P.response||P.between_frames||Table.Moving)return false;
            if(Free>=0 && (!P.free_ball_available||Free>=B.Count||On(Free)||!B[Free].live))Free=-1;
            var original=Table.Snapshot();
            bool visible=Visible(B[0].Position),blocked=Snookered;
            if(!Table.Strike(shot.direction,shot.power,shot.follow,shot.side))return false;
            oldPoints=Remaining;
            P.original=original;P.oldPhase=P.phase;P.straight=visible;
            P.oldHand=beforeHand=P.cue_in_hand;
            P.cue_in_hand=false;
            Last=shot;Last.escape|=blocked;
            nominated=P.phase==0?(shot.ball>0&&shot.ball<B.Count&&B[shot.ball].value>=2?B[shot.ball].value:7):P.phase;
            P.shot_count++;
            float tempo=Skills(P.active)[9];
            P.frame_seconds+=F.timed?(P.frame_seconds<300?14.8f:9.9f)*(1.02f-.028f*tempo):Max(7f,30-1.09f*tempo);
            LastFoul=LastPoints=0;
            return true;
        }
        public bool Step()
        {
            if(!Table.Moving)return false;
            Table.Step();
            if(Table.Moving)return false;
            P.frame_seconds+=Table.Ticks*Dt;
            Settle();
            return true;
        }
        void CloseBreak()
        {
            if(P.current_break<=0)return;
            var n=P.stats[P.active];
            n.breaks++;n.break_points+=P.current_break;
            if(P.current_break>=50)n.fifties++;
            if(P.current_break>=100)n.centuries++;
            if(P.current_break==147)n.maximums++;
            P.current_break=0;
        }
        void EndVisit(){CloseBreak();P.active=1-P.active;}
        void Score(int points)
        {
            int side=P.active;
            P.scores[side]+=points;P.current_break+=points;
            P.high_break[side]=Max(P.high_break[side],P.current_break);
            P.stats[side].highest=P.high_break[side];
        }
        void FinalBlack()
        {
            if(P.scores[0]!=P.scores[1]){Frame(P.scores[0]>P.scores[1]?0:1);return;}
            CloseBreak();P.phase=7;P.active=Dice()<.5f?0:1;
            Respot(6);InHand();P.message="Level scores   /   Re-spotted black";
        }
        void Settle()
        {
            int offender=P.active, incoming=1-offender;
            int first=Table.FirstHit;
            bool wrong=first<1 || (Free>0?first!=Free:B[first].value!=nominated);
            int foul=wrong?Max(4,Max(nominated,first<1?0:B[first].value)):0;
            int actual=0;bool freeDown=false;
            foreach(int i in Table.Sunk)
            {
                int value=B[i].value;
                if(i==Free)freeDown=true;
                else if(value==nominated)actual++;
                else foul=Max(foul,Max(4,Max(value,nominated)));
            }
            int points=nominated==1?actual+(freeDown?1:0):actual>0||freeDown?nominated:0;
            if(Free>=0 && B[0].live && points==0 && foul==0 && Snookered && (Reds>0||P.phase<6))
            {
                B[Free].live=false;
                if(!Snookered)foul=Max(4,Max(nominated,B[Free].value));
                B[Free].live=true;
            }
            for(int i=6;i>=1;i--)
                if(!B[i].live && Table.Sunk.Contains(i) && (P.phase<=1||foul>0||i==Free))Respot(i);
            Free=-1;P.free_ball_available=false;
            var n=P.stats[offender];n.shots++;
            if(Last.attack || points>0 && foul==0)
            {
                n.attempts++;
                if(Last.longShot)n.long_attempts++;
                if(points>0&&foul==0){n.pots++; if(Last.longShot)n.long_pots++;}
            }
            else n.safety_attempts++;
            if(Last.escape){n.escape_attempts++;if(foul==0)n.escapes++;}
            int next=Reds>0?1:Max(2,P.phase);
            if(foul>0)
            {
                LastFoul=foul;n.fouls++;n.foul_points+=foul;
                bool needed=Abs(P.scores[0]-P.scores[1])>oldPoints;
                P.scores[incoming]+=foul;EndVisit();P.phase=next;
                if(P.oldPhase==7){FinalBlack();return;}
                bool miss=wrong && (P.straight && P.miss_sequence>0 || !needed && Abs(P.scores[0]-P.scores[1])<=Remaining);
                if(miss && P.straight && P.miss_sequence>=2)
                {
                    Frame(incoming);P.message="Third miss after warning   /   Frame forfeited";return;
                }
                P.free_ball_available=!B[0].live?InHand():Snookered;
                P.canRestore=miss;
                P.message=(miss?"Foul and a miss":"Foul")+"   +"+foul+"   "+Name(incoming);
                P.response=true;
                if(ManualSide!=incoming || F.watch)
                {
                    int choice=0;
                    if(miss&&P.straight&&P.miss_sequence>=1)choice=2;
                    else if(!P.free_ball_available && FindPot().quality<.411f)choice=miss&&!P.straight?2:1;
                    Respond(choice);
                }
                return;
            }
            P.original=null;P.miss_sequence=0;
            if(points>0)
            {
                LastPoints=points;
                Score(points);n.balls_potted+=actual+(freeDown?1:0);
                P.message=Name(offender)+"    +"+points+"     /     Break "+P.current_break;
                if(P.phase==1)P.phase=0;
                else if(P.phase==0)P.phase=Reds>0?1:2;
                else if(actual>0)
                {
                    if(P.phase==7){FinalBlack();return;}
                    P.phase++;
                }
            }
            else
            {
                P.phase=next;EndVisit();
                if(Snookered)n.snookers_laid++;
                if(!Last.attack && FindPot().quality<.53f)n.safeties++;
                P.message=Snookered?Name(P.active)+" snookered":Name(P.active)+" at the table";
            }
            CheckFrame();
        }
        // 0 accepts the table, 1 sends the offender back, 2 replaces the original position.
        public void Respond(int choice)
        {
            if(!P.response || choice<0 || choice>2 || (choice==2&&!P.canRestore))return;
            P.response=false;
            if(choice!=0)
            {
                P.active=1-P.active;
                P.free_ball_available=false;
                if(choice==2)
                {
                    Table.Load(P.original);P.phase=P.oldPhase;P.cue_in_hand=beforeHand;
                    P.miss_sequence=P.straight?P.miss_sequence+1:0;
                    P.message+=P.miss_sequence>=2?"   /   Final warning":"   /   Replaced";
                }
                else {P.message+="   /   Play again";P.miss_sequence=0;}
            }
            else P.miss_sequence=0;
            if(P.free_ball_available)P.message+="   /   Free ball";
            P.original=null;P.canRestore=false;CheckFrame();
        }
        public void Timeout()
        {
            if(Table.Moving||EndedFrame||P.response||!F.timed)return;
            int offender=P.active;
            int value=Max(4,P.phase);
            P.shot_count++;P.frame_seconds+=P.frame_seconds<300?15:10;
            P.stats[offender].shots++;P.stats[offender].fouls++;P.stats[offender].foul_points+=value;
            P.scores[1-offender]+=value;LastFoul=value;LastPoints=0;
            EndVisit();P.phase=Reds>0?1:Max(2,P.phase);
            Free=-1;P.free_ball_available=false;P.message="Time foul    +"+value;
            if(P.phase==7)FinalBlack();else CheckFrame();
        }
        void CheckFrame()
        {
            int lead=P.scores[0]>P.scores[1]?0:1;
            if(F.timed && P.frame_seconds>=600)
            {
                if(P.scores[0]!=P.scores[1])Frame(lead);
                else {P.phase=7;for(int i=1;i<B.Count;i++)B[i].live=i==6;FinalBlack();}
                return;
            }
            if((Needed>=4 || P.phase==7 && Needed>=1) && (P.active!=lead || P.current_break==0))Frame(lead);

        }
        public void Frame(int winner)
        {
            if(EndedFrame||Table.Moving)return;
            CloseBreak();
            P.frames[winner]++;P.between_frames=true;P.response=false;
            foreach(var n in P.stats)n.frames_measured++;
            P.stats[winner].frames_won++;P.stats[1-winner].frames_lost++;
            P.finished=P.frames[winner]>=F.target;
            if(P.finished){P.stats[winner].wins=1;P.stats[1-winner].losses=1;}
            P.message=Name(winner)+(P.finished?" wins the match":" wins the frame");
            P.original=null;
        }
    }
}
