using System;
using static System.Math;

namespace Snooker
{
    public sealed partial class Match
    {
        // Keep the live points, player, break and remaining colours. Only unplayed
        // strokes are modelled. They have their own counter in both games.
        public void FastForward(bool whole)
        {
            if(Table.Moving||P.finished)return;
            if(P.response)Respond(0);
            P.instant=true;
            do
            {
                if(P.between_frames)BeginFrame();
                int reds=Reds;
                bool blocked=Snookered&&!P.free_ball_available;
                float position=Clamp(FindPot().quality+.14f,.22f,.95f);
                for(int clock=0;!EndedFrame;clock++)
                {
                    int s=P.active;var stats=P.stats[s];var a=Skills(s);
                    int on=P.phase==0?Dice()<.61f?7:Dice()<.56f?6:5:P.phase;
                    bool distance=position<.52f;
                    bool tryPot=!blocked && (clock>=92||P.current_break>0||Dice()<position*.63f+a[8]*.017f);
                    float craft=(a[4]*2+a[6]+a[3]+(distance?a[0]:P.phase>1?a[10]:a[1])*3)/140;
                    float probability=Clamp(.297f+craft*.535f+position*.292f-(distance ? .091f:0),.19f,.982f);
                    stats.shots++;stats.model_shots++;P.shot_count++;
                    P.frame_seconds+=F.timed?(P.frame_seconds<300?14.8f:9.9f)*(1.02f-.028f*a[9]):Max(6,29-a[9]);
                    bool foul=Dice()<(blocked ? .276f-.0105f*a[7]:.031f-.001f*a[4]);
                    if(blocked){stats.escape_attempts++;if(!foul)stats.escapes++;}
                    if(tryPot){stats.attempts++;if(distance)stats.long_attempts++;}
                    else stats.safety_attempts++;
                    blocked=false;
                    if(foul)
                    {
                        int cost=Max(4,on);
                        stats.fouls++;stats.foul_points+=cost;
                        P.scores[1-s]+=cost;EndVisit();
                        if(P.phase==7 && P.scores[0]!=P.scores[1]){Frame(P.scores[0]>P.scores[1]?0:1);break;}
                        P.phase=reds>0?1:Max(2,P.phase);
                        position=.78f;
                    }
                    else if(tryPot && Dice()<probability)
                    {
                        stats.pots++;stats.balls_potted++;
                        if(distance)stats.long_pots++;
                        Score(on);
                        if(P.phase==1){reds--;P.phase=0;}
                        else if(P.phase==0)P.phase=reds>0?1:2;
                        else if(P.phase==7)
                        {
                            if(P.scores[0]!=P.scores[1]){Frame(P.scores[0]>P.scores[1]?0:1);break;}
                            EndVisit();
                        }
                        else P.phase++;
                        position=Clamp(.425f+(a[2]+a[5]+a[1])*.009f+Normal()*.22f,.18f,.98f);
                    }
                    else
                    {
                        if(!tryPot)
                        {
                            blocked=Dice()<.025f+.009f*a[7];
                            if(blocked)stats.snookers_laid++;
                            if(blocked||Dice()<.39f+.026f*a[7])stats.safeties++;
                        }
                        position=Clamp((tryPot ? .69f:.423f)+Normal()*.33f,.08f,.94f);
                        EndVisit();P.phase=reds>0?1:Max(2,P.phase);
                    }
                    int lead=P.scores[0]>P.scores[1]?0:1;
                    int remaining=reds*8+(P.phase==0?34:P.phase==1?27:28-P.phase*(P.phase-1)/2);
                    bool conceded=(Abs(P.scores[0]-P.scores[1])-remaining>(P.phase==7?0:3*Max(4,P.phase))) &&
                        (P.active!=lead || P.current_break==0);
                    if(conceded || F.timed && P.frame_seconds>=600 && P.scores[0]!=P.scores[1])Frame(lead);
                }
                // A modelled frame can be displayed or left, never resumed mid-stroke.
                P.response=false;P.original=null;P.free_ball_available=false;
            }while(whole&&!P.finished);
        }
    }
}
