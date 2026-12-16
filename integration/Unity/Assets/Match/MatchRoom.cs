using System;
using UnityEngine;
using static UnityEngine.Mathf;
using static Snooker.Craft;

namespace Snooker
{
    // One playable table per private Android activity. The career application
    // remains the only owner of the tournament draw, contracts and rankings.
    public sealed partial class MatchRoom : MonoBehaviour
    {
        public Match game;
        Studio room;
        Acoustics audioBus;
        Position p=>game.P;
        Fixture f=>game.F;
        float debt,rest,delivery=-1,hold,shotClock;
        int speed=1,manualSide=-1;
        readonly float[] rates={.5f,1,2,4,8};
        bool paused,safe,lines=true,leaving,place,cut=true;
        bool stats,settings,help;
        int statsScope;
        Stroke aim;
        PlanarTable clip;
        BallState[] replayStart;
        Stroke replayShot;

        float lastPocket;
        int queuedAction;
        int previousPots;
        Vector2 startTouch,previousTouch;
        bool dragging,aimShift,spinTouch,powerTouch;
        float x0,y0,scale=1,width=1280,height=720;
        bool Mine=>p.active==manualSide&&!f.watch;
        bool Blocked=>paused||stats||settings||help;
        bool Still=>clip==null&&!game.Table.Moving&&delivery<0;
        bool Aiming=>Still&&!game.EndedFrame&&!p.response;
        PlanarTable Active=>clip??game.Table;
        public static string CheckArt(Transform host)
        {
            var game=new Match(Standards.Sample(3,App.Promoter));
            var art=new Studio(host,game);
            try
            {
                var stroke=game.PlanShot();
                foreach(Studio.View view in Enum.GetValues(typeof(Studio.View)))
                {
                    art.Set(view);art.CameraFrame(game.Table,stroke.direction,true,0,true);
                    art.Sight(game.Table,stroke,true,true,.064f);
                }
                return art.totals[3]+" visible triangles with audience, 22 balls and 5 cameras";
            }
            finally{art.Dispose();}
        }
        void Start()
        {
            Screen.sleepTimeout=SleepTimeout.NeverSleep;
            Application.targetFrameRate=60;
            QualitySettings.antiAliasing=2;
            try
            {
                game=new Match(Link.Read());
                room=new Studio(transform,game);
                room.cinema.bloom=PlayerPrefs.GetInt("table.glow",1)!=0;
                audioBus=new Acoustics(gameObject);game.Table.Contact=audioBus.Play;
                Refresh(true);
                if(p.response){manualSide=p.active;game.ManualSide=manualSide;}
                Save();
            }
            catch(Exception e)
            {
                Debug.LogException(e);enabled=false;Link.Return(true);
            }
        }
        void OnDestroy(){audioBus?.Dispose();room?.Dispose();if(disc)Destroy(disc);}
        void Save()
        {
            if(!game.Table.Moving)Link.Save(game.Save());
        }
        void Exit(bool classic=false)
        {
            if(leaving)return;
            if(!Still){queuedAction=1;paused=false;settings=help=stats=false;return;}
            if(!Link.Save(game.Save())){p.message="Save failed. Check free space and try again.";return;}
            leaving=true;Link.Return(classic);
        }
        void Refresh(bool reset=false)
        {
            safe=false;place=false;
            rest=game.EndedFrame?2.45f:1.55f;
            shotClock=f.timed?(p.frame_seconds<300?15:10):0;
            if(!game.EndedFrame && !p.response)
            {
                // Manual play starts with a neutral line, not the AI's best pot.
                if(Mine)
                {
                    aim=new Stroke{direction=V2.right,power=1.6f,ball=-1};
                    Turn(0);
                }
                else
                {
                    aim=game.PlanShot(false,true);
                    if(aim.ball<1)aim=new Stroke{direction=V2.right,power=1.6f,ball=1};
                }
            }
            room.Sync(game.Table,0,reset);
            cut=true;
            UpdateScene(0);
        }
        void Select(Studio.View view){room.Set(view);cut=true;UpdateScene(0);}
        void Turn(float radians)
        {
            aim.direction=aim.direction.Rotate(radians).normalized;
            var route=game.Table.Aim(aim.direction,aim.power,aim.follow,aim.side);
            aim.ball=route.target;
            aim.attack=route.target>0 && !safe;
            aim.longShot=route.target>0&&(route.contact-route.start).magnitude>1.36f;
        }
        void Manual(int side)
        {
            manualSide=manualSide==side?-1:side;
            game.ManualSide=manualSide;
            if(Aiming)Refresh();
            if(Mine && Aiming)Select(Studio.View.Cue);
            else if(room.Current==Studio.View.Cue)Select(Studio.View.Television);
        }

        void StartDelivery()
        {
            if(!Aiming)return;
            delivery=0;place=false;
        }
        void Contact()
        {
            delivery=-1;
            replayStart=game.Table.Snapshot();replayShot=aim;
            previousPots=p.stats[0].pots+p.stats[1].pots;
            if(!game.Start(aim)){p.message="Choose a new direction";Refresh();return;}
            audioBus.Play(3,game.B[0].Position,aim.power);debt=0;
        }
        void AfterStroke()
        {
            if(game.LastPoints>0&&(p.current_break>=50||game.Last.longShot||game.EndedFrame))audioBus.Play(4,V2.zero,1);
            else if(game.EndedFrame)audioBus.Play(4,V2.zero,1);
            if(p.stats[0].pots+p.stats[1].pots>previousPots)lastPocket=1.41f;
            bool session=game.EndedFrame&&!p.finished&&f.target>=10&&(p.frames[0]+p.frames[1])%8==0;
            if(session){paused=true;p.message="End of session   /   Play to resume";}
            if(!Mine&&room.Current==Studio.View.Cue)Select(Studio.View.Television);
            Refresh();Save();
        }
        void Replay()
        {
            if(clip!=null){StopReplay();return;}
            if(replayStart==null||!Still)return;
            clip=new PlanarTable();clip.Load(replayStart);clip.Contact=audioBus.Play;
            clip.Strike(replayShot.direction,replayShot.power,replayShot.follow,replayShot.side);
            room.Sync(clip,0,true);cut=true;debt=0;hold=0;
            audioBus.Play(3,clip.Balls[0].Position,replayShot.power);
        }
        void StopReplay()
        {
            if(clip==null)return;
            clip=null;room.Sync(game.Table,0,true);cut=true;debt=0;rest=Max(rest,.92f);
        }
        void Fast(bool all)
        {
            StopReplay();paused=false;settings=help=stats=false;
            if(game.Table.Moving||delivery>=0){queuedAction=all?3:2;return;}
            if(p.finished)return;
            game.FastForward(all);
            paused=!p.finished;
            replayStart=null;Refresh(true);Save();
            if(p.finished)audioBus.Play(4,V2.zero,1);
        }
        void Response(int value){game.Respond(value);Refresh();Save();}
        void Update()
        {
            if(leaving||game==null)return;
            if(Input.GetKeyDown(KeyCode.Escape))
            {
                if(help||settings||stats)help=settings=stats=false;
                else if(clip!=null)StopReplay();else Exit();
                return;
            }
            float dt=Min(.105f,Time.unscaledDeltaTime);
            audioBus.Tick(dt);lastPocket=Max(0,lastPocket-dt);
            if(!Blocked&&!p.response)Inputs();
            if(queuedAction!=0 && Still)
            {
                int action=queuedAction;queuedAction=0;
                if(action==1)Exit();else Fast(action==3);return;
            }
            if(clip!=null && !stats&&!settings&&!help)
            {
                debt+=dt*.42f;
                while(clip.Moving&&debt>=PlanarTable.Dt){clip.Step();debt-=PlanarTable.Dt;}
                if(!clip.Moving && (hold+=dt)>.79f)StopReplay();
            }
            else if(!Blocked&&!p.finished&&!p.response)
            {
                float played=dt*(Mine&&Aiming?1:rates[speed]);
                if(game.Table.Moving)
                {
                    debt+=played;
                    while(game.Table.Moving && debt>=PlanarTable.Dt)
                    {
                        debt-=PlanarTable.Dt;
                        if(game.Step()){debt=0;AfterStroke();break;}
                    }
                }
                else if(delivery>=0)
                {
                    delivery+=played;
                    if(delivery>=.481f)Contact();
                }
                else if(p.between_frames)
                {
                    rest-=played;
                    if(rest<=0){game.BeginFrame();Refresh(true);Save();}
                }
                else if(!Mine)
                {
                    rest-=played;
                    if(rest<=0)StartDelivery();
                }
                else if(f.timed && (shotClock-=dt)<=0)
                {
                    game.Timeout();AfterStroke();
                }
            }
            UpdateScene(dt);
        }
        void UpdateScene(float dt)
        {
            room.Sync(Active,dt);
            var shot=clip==null?aim:replayShot;
            room.CameraFrame(Active,shot.direction,Mine,dt,cut);cut=false;
            float pull=delivery>=0 ? .186f*Sin(PI*Pow(Clamp01(delivery/.481f),2)):.0165f*(1+Sin(3.21f*Time.time));
            room.Sight(Active,shot,clip==null&&!game.EndedFrame&&!game.Table.Moving&&!p.response,
                Mine&&lines&&delivery<0,pull);
        }
        void Inputs()
        {
            if(Input.touchCount>=2)
            {
                Touch a=Input.GetTouch(0),b=Input.GetTouch(1);
                float zoom=((a.position-a.deltaPosition)-(b.position-b.deltaPosition)).magnitude/Max(1,(a.position-b.position).magnitude);
                if(zoom>.41f&&zoom<1.78f)room.Rotate(0,0,zoom);
                dragging=aimShift=powerTouch=spinTouch=false;return;
            }
            Vector2 point=Input.mousePosition;
            Vector2 gui=new Vector2((point.x-x0)/scale,(Screen.height-point.y-y0)/scale);
            if(Input.GetMouseButtonDown(0))
            {
                previousTouch=startTouch=point;
                dragging=aimShift=powerTouch=spinTouch=false;
                if(gui.y<93||gui.y>height-126)return;
                if(Mine&&Aiming && gui.x>width-188)
                {
                    if((gui-SpinCentre).magnitude<79)spinTouch=true;
                    else if(gui.y>=PowerBox.y-16 && gui.y<=PowerBox.yMax+20)powerTouch=true;
                }
                else if(!Mine || !Aiming || gui.x>=169)dragging=true;
            }
            if(Input.GetMouseButton(0))
            {
                if(Mine&&Aiming)
                {
                    if(spinTouch)
                    {
                        var v=Vector2.ClampMagnitude((gui-SpinCentre)/61,1);
                        aim.side=v.x;aim.follow=-v.y;
                    }
                    if(powerTouch)aim.power=Lerp(.18f,5.25f,1-Clamp01((gui.y-PowerBox.y)/PowerBox.height));
                }
                if(dragging)
                {
                    Vector2 delta=point-previousTouch;
                    if((point-startTouch).magnitude>6*scale)aimShift=true;
                    if(aimShift)
                    {
                        if(Mine&&Aiming&&!place&&room.Current!=Studio.View.Orbit)
                            Turn(-delta.x/Screen.width*(room.Current==Studio.View.Cue ? .23f:1.10f));
                        else if(!place)room.Rotate(-delta.x*179/Screen.width,delta.y*87/Screen.height,1);
                    }
                    previousTouch=point;
                }
            }
            if(Input.GetMouseButtonUp(0))
            {
                if(dragging&&!aimShift&&room.TablePoint(point,out V2 aimAt))
                {
                    if(Mine&&Aiming)
                    {
                        if(place)
                        {
                            if(game.PlaceWhite(aimAt)){Refresh();Save();}
                            else p.message="Place the white inside the D";
                        }
                        else if(room.Current!=Studio.View.Cue && (aimAt-game.B[0].Position).magnitude>.028f)
                        {aim.direction=(aimAt-game.B[0].Position).normalized;Turn(0);}
                    }
                    else if(room.Current==Studio.View.Orbit && Abs(aimAt.x)<1.9f && Abs(aimAt.y)<1.1f)room.PointAt(aimAt);
                }
                dragging=aimShift=powerTouch=spinTouch=false;
            }
        }
    }
}
