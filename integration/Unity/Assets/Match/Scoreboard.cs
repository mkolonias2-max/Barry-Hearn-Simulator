using UnityEngine;
using static UnityEngine.Mathf;
using static Snooker.Craft;

namespace Snooker
{
    public sealed partial class MatchRoom
    {
        static readonly Color board=new Color(.014f,.039f,.059f,.965f), dark=new Color(.035f,.071f,.098f,.946f),
           rule=new Color(.304f,.36f,.42f,.44f), warm=RGB(0xefd097), silver=RGB(0xadbdca), paper=RGB(0xf7f4e9);
        static readonly string[] views={"TV","Overhead","Cue view","Orbit","Director"};
        static readonly string[] scopes={"Match","Tournament","Season","Lifetime"};
        static readonly string[] statsKeys={"Shots","Pot success","Long pots","Safety success","Escapes","Snookers laid",
            "Balls potted","Average break","Highest break","50+  /  100+  /  147","Fouls  /  points given","Frames won  /  lost"};
        Color Accent=>f.promoter?RGB(0xf1ba71):RGB(0x74e1c4);
        GUIStyle type;
        Texture2D disc;
        bool PaintNow=>Event.current.type==EventType.Repaint;
        Rect PowerBox=>new Rect(width-110,349,38,Max(116,height-555));
        Vector2 SpinCentre=>new Vector2(width-91,198);
        void PrepareGui()
        {
            if(type!=null)return;
            type=new GUIStyle(GUI.skin.label){font=Resources.Load<Font>("BarlowCondensed-SemiBold"),richText=false,
               padding=new RectOffset(),alignment=TextAnchor.MiddleCenter,wordWrap=false,clipping=TextClipping.Clip};
            disc=new Texture2D(128,128,TextureFormat.RGBA32,false);
            var pixels=new Color32[128*128];
            for(int y=0;y<128;y++)for(int x=0;x<128;x++)
            {
                float d=(new Vector2(x,y)-new Vector2(63.5f,63.5f)).magnitude;
                pixels[x+128*y]=new Color(1,1,1,Clamp01(63.55f-d));
            }
            disc.SetPixels32(pixels);disc.Apply(false,true);
        }
        void Box(Rect r,Color color,Texture tex=null)
        {
            if(!PaintNow||r.width<=0||r.height<=0)return;
            var old=GUI.color;GUI.color=color;GUI.DrawTexture(r,tex?tex:Texture2D.whiteTexture);GUI.color=old;
        }
        void Dot(float x,float y,float r,Color c)=>Box(new Rect(x-r,y-r,2*r,2*r),c,disc);
        void Print(Rect rect,string text,int size,Color color,TextAnchor anchor=TextAnchor.MiddleCenter)
        {
            if(!PaintNow)return;
            type.fontSize=size;type.normal.textColor=color;type.alignment=anchor;GUI.Label(rect,text,type);
        }
        bool Key(Rect r,string value,bool selected=false,bool enabled=true,int size=21)
        {
            var background=selected?Accent:dark;
            if(!enabled)background=board;
            Box(r,background);Box(new Rect(r.x,r.y,r.width,1.42f),selected?paper:rule);
            Print(r,value,size,enabled?selected?board:paper:new Color(.37f,.439f,.49f));
            return enabled && GUI.Button(r,GUIContent.none,GUIStyle.none);
        }
        void Header(bool enabled)
        {
            float mid=width*.5f;
            Box(new Rect(-x0/scale,-y0/scale,Screen.width/scale,83+y0/scale),board);
            Box(new Rect(0,81,width,2),rule);
            Print(new Rect(mid-195,2,390,30),f.title.ToUpperInvariant(),22,warm);
            Print(new Rect(mid-144,31,288,23),f.round+"    /    FIRST TO "+f.target,17,silver);
            Print(new Rect(mid-170,53,340,26),f.timed?"SHOOT OUT    "+CeilToInt(Max(0,600-p.frame_seconds))+"s":
                "FRAME  "+(p.frames[0]+p.frames[1]+(game.EndedFrame?0:1))+"     /     "+game.Remaining+" LEFT",17,Accent);
            for(int s=0;s<2;s++)
            {
                bool active=s==p.active&&!game.EndedFrame;
                float a=s==0?mid-507:mid+181;
                Color c=active?Accent:paper;
                Box(new Rect(a,80,326,3),active?Accent:rule);
                Print(new Rect(a+(s==0?0:128),7,198,36),f.players[s].name,26,c,s==0?TextAnchor.MiddleRight:TextAnchor.MiddleLeft);
                string caption=active?"BREAK  "+p.current_break:"BEST  "+p.high_break[s];
                if(active && Mine)caption="YOU    /    "+caption;
                Print(new Rect(a+(s==0?0:128),40,198,31),caption,19,active?warm:silver,s==0?TextAnchor.MiddleRight:TextAnchor.MiddleLeft);
                Print(new Rect(a+(s==0?196:56),6,74,63),p.scores[s].ToString(),45,c);
                Box(new Rect(a+(s==0?270:6),15,50,48),dark);
                Print(new Rect(a+(s==0?270:6),15,50,48),p.frames[s].ToString(),32,warm);
            }
            if(!enabled)return;
            if(Key(new Rect(5,11,117,57),p.finished?"Return":"Save & exit",false,clip==null,20))Exit();
            if(Key(new Rect(width-123,11,118,57),"Options",false,clip==null,20))settings=true;
        }
        void Tip()
        {
            var centre=SpinCentre;float x=centre.x,y=centre.y;
            Box(new Rect(x-84,y-99,168,193),board);
            Print(new Rect(x-77,y-98,154,26),"CUE TIP",16,Accent);
            Dot(x,y,66,RGB(0xc8bc9c));Dot(x-1,y-2,64,paper);
            Dot(x-16,y-16,40,RGB(0xfffcf4));
            Box(new Rect(x-.61f,y-60,1.22f,120),rule);Box(new Rect(x-60,y-.61f,120,1.22f),rule);
            Dot(x+aim.side*61,y-aim.follow*61,10,board);Dot(x+aim.side*61,y-aim.follow*61,7,RGB(0xcd2637));
            Print(new Rect(x-84,y+65,168,26),aim.follow>.14f?"FOLLOW":aim.follow<-.14f?"DRAW":"STUN",16,paper);
            var r=PowerBox;float v=InverseLerp(.18f,5.25f,aim.power);
            Box(new Rect(x-84,298,168,r.height+104),board);
            Print(new Rect(x-84,303,168,37),"POWER   "+RoundToInt(100*v)+"%",20,Accent);
            Box(r,rule);Box(new Rect(r.x,r.yMax-r.height*v,r.width,r.height*v),Accent);
            Box(new Rect(x-37,r.yMax-r.height*v-2,74,5),paper);
            for(int i=0;i<11;i++)Box(new Rect(r.x-21,r.y+r.height*i/10,10,1.63f),silver);
            if(Key(new Rect(x-79,r.yMax+8,158,43),"Centre tip",false,true,18))aim.follow=aim.side=0;
        }
        void ManualBar()
        {
            Tip();
            float y=102;
            if(Key(new Rect(7,y,148,51),"Fine left"))Turn(.00071f);
            if(Key(new Rect(7,y+57,148,51),"Fine right"))Turn(-.00071f);
            if(Key(new Rect(7,y+114,148,51),"Find a pot")){var pot=game.FindPot(game.Free);if(pot.ball>0){aim=pot;safe=false;}else p.message="No clear pot";}
            if(Key(new Rect(7,y+171,148,51),"Safety",safe)){safe=true;aim=game.PlanShot(true);}
            if(Key(new Rect(7,y+228,148,51),"Guides",lines))lines=!lines;
            if(p.cue_in_hand&&Key(new Rect(7,y+285,148,51),place?"Cancel":"Move white",place))
            {place=!place;if(place)Select(Studio.View.Overhead);}
            if(p.free_ball_available && Key(new Rect(7,y+342,148,51),game.Free>0?Match.Names[game.B[game.Free].value]:"Free ball"))
            {
                int next=game.Free+1;
                while(next<22 && (next==0||!game.B[next].live||game.On(next)))next++;
                game.Free=next==22?-1:next;
                if(game.Free>0){aim.direction=(game.B[game.Free].Position-game.B[0].Position).normalized;Turn(0);}
            }
            if(Key(new Rect(width-170,height-192,162,63),"STRIKE",true,!place,27))StartDelivery();
        }
        void Toolbar()
        {
            float mid=width*.5f;
            var r=new Rect(0,height-118,width,46);
            Box(r,board);
            if(clip!=null)Print(r,"SLOW MOTION    /    0.42x",23,Accent);
            else if(p.finished)Print(r,p.message.ToUpperInvariant(),28,warm);
            else
            {
                int value=p.phase;
                int needed=game.Needed;
                Dot(35,r.y+23,14,silver);Dot(35,r.y+23,12,value==0?warm:Studio.Paint(value));
                string target=game.Free>0?"Free "+Match.Names[game.B[game.Free].value]:Match.Names[value];
                Print(new Rect(57,r.y,220,46),game.EndedFrame?"Frame complete":target+"   /   "+game.Reds+" reds",20,paper,TextAnchor.MiddleLeft);
                string status=queuedAction!=0?"Finishing this stroke":place?"Tap inside the D":p.message;
                Print(new Rect(245,r.y,width-490,46),status,22,lastPocket>0?warm:paper);
                string right=needed>0?needed+" snooker"+(needed==1?"":"s")+" needed":
                    f.timed&&Mine?CeilToInt(shotClock)+" s":Mine&&lines?"Gold object  /  Cyan white":f.watch?"Spectator":"Best of "+(2*f.target-1);
                Print(new Rect(width-245,r.y,222,46),right,19,needed>0?warm:Accent,TextAnchor.MiddleRight);
            }
            Box(new Rect(-x0/scale,height-72,Screen.width/scale,Screen.height/scale-height+72),board);
            float y=height-67;
            if(p.finished)
            {
                if(Key(new Rect(mid-398,y,205,58),"Statistics"))stats=true;
                if(Key(new Rect(mid-183,y,366,58),f.promoter?"Return to stable":"Return to career",true))Exit();
                if(Key(new Rect(mid+193,y,205,58),clip==null?"Last shot":"End replay",false,replayStart!=null))Replay();
                return;
            }
            float w=(width-55)/8;
            Rect Entry(int i)=>new Rect(6+i*(w+6),y,w,58);
            bool playing=clip==null;
            if(Key(Entry(0),paused?"Resume":"Pause",paused,playing))paused=!paused;
            if(Key(Entry(1),rates[speed]+"x",false,playing))speed=(speed+1)%rates.Length;
            if(Key(Entry(2),views[(int)room.Current]))Select((Studio.View)(((int)room.Current+1)%5));
            if(f.watch)
            {
                if(Key(Entry(3),"Next shot",false,Aiming))StartDelivery();
            }
            else if(Key(Entry(3),manualSide<0?"Take over":"Auto play",manualSide>=0,playing && queuedAction==0 && !p.response))
            {
                Manual(manualSide>=0?manualSide:f.promoter?p.active:0);paused=false;
            }
            if(Key(Entry(4),"Statistics",false,playing))stats=true;
            if(Key(Entry(5),playing?"Replay":"End replay",false,replayStart!=null&&(Still||!playing)))Replay();
            if(Key(Entry(6),"Instant frame",false,playing))Fast(false);
            if(Key(Entry(7),"Instant match",false,playing))Fast(true);
        }
        void Choice()
        {
            float x=width*.5f,y=height*.5f;
            Box(new Rect(x-382,y-104,764,208),board);
            Print(new Rect(x-360,y-90,720,54),p.message,26,warm);
            Print(new Rect(x-360,y-38,720,36),"Choose how play continues",20,paper);
            if(Key(new Rect(x-362,y+15,232,61),"Play from here",true))Response(0);
            if(Key(new Rect(x-116,y+15,232,61),"Opponent again"))Response(1);
            if(Key(new Rect(x+130,y+15,232,61),"Replace balls",false,p.canRestore))Response(2);
        }
        static string Pct(int a,int b)=>b<=0?"—":$"{a} / {b}    {100f*a/b:0.0}%";
        static string Cell(Numbers n,int i)
        {
            switch(i)
            {
                case 0:return n.shots+"  ("+n.model_shots+" instant)";
                case 1:return Pct(n.pots,n.attempts);
                case 2:return Pct(n.long_pots,n.long_attempts);
                case 3:return Pct(n.safeties,n.safety_attempts);
                case 4:return Pct(n.escapes,n.escape_attempts);
                case 5:return n.snookers_laid.ToString();
                case 6:return n.balls_potted.ToString();
                case 7:return n.breaks==0?"—":((float)n.break_points/n.breaks).ToString("0.0");
                case 8:return n.highest.ToString();
                case 9:return $"{n.fifties}  /  {n.centuries}  /  {n.maximums}";
                case 10:return $"{n.fouls}  /  {n.foul_points}";
                default:return $"{n.frames_won}  /  {n.frames_lost}";
            }
        }
        void Stats()
        {
            float left=(width-872)/2,top=(height-606)/2;
            Box(new Rect(left,top,872,606),board);
            for(int i=0;i<4;i++)if(Key(new Rect(left+15+211*i,top+14,203,49),scopes[i],statsScope==i))statsScope=i;
            for(int i=0;i<12;i++)
            {
                var cell=new Rect(left+12,top+112+35*i,848,34);
                if(i%2==0)Box(cell,dark);
                Print(cell,statsKeys[i],18,silver);
            }
            for(int i=0;i<2;i++)
            {
                float x=left+23+553*i;var player=f.players[i];
                Print(new Rect(x,top+64,270,48),player.name,25,warm);
                var n=p.stats[i];
                if(statsScope>0&&player.history?.Length>=statsScope)n=n.Add(player.history[statsScope-1]);
                for(int j=0;j<12;j++)Print(new Rect(x,top+112+35*j,270,34),Cell(n,j),20,paper);
            }
            if(Key(new Rect(left+238,top+544,396,50),"Close"))stats=false;
        }
        void Options()
        {
            float left=(width-810)/2,top=(height-548)/2;
            Box(new Rect(left,top,810,548),board);
            Print(new Rect(left,top+7,810,57),"M A T C H   T A B L E",24,warm);
            for(int i=0;i<views.Length;i++)if(Key(new Rect(left+15+157*i,top+75,150,55),views[i],(int)room.Current==i))Select((Studio.View)i);
            if(Key(new Rect(left+15,top+148,250,53),audioBus.Muted?"Sound off":"Sound on",!audioBus.Muted))audioBus.SetMute(!audioBus.Muted);
            if(Key(new Rect(left+276,top+148,250,53),room.cinema.bloom?"Glow on":"Glow off",room.cinema.bloom))
            {
                room.cinema.bloom=!room.cinema.bloom;PlayerPrefs.SetInt("table.glow",room.cinema.bloom?1:0);
            }
            if(Key(new Rect(left+537,top+148,250,53),"Aim guides",lines))lines=!lines;
            if(f.promoter&&!f.watch)
            {
                for(int i=0;i<2;i++)if(Key(new Rect(left+15+i*393,top+218,385,57),"Control  /  "+f.players[i].name,manualSide==i,Still))Manual(i);
            }
            else if(f.plans!=null&&f.plans.Length>0&&!f.watch)
            {
                if(Key(new Rect(left+15,top+218,775,57),"Tactical plan    /    "+f.plans[p.plan].name,false,Still&&(p.shot_count==0||p.between_frames)))
                {
                    p.plan=(p.plan+1)%f.plans.Length;
                    Refresh();Save();
                }
            }
            Print(new Rect(left+15,top+289,780,46),"Drag sideways to aim. Tap the table in overhead view to choose a line.",21,paper);
            Print(new Rect(left+15,top+336,780,46),"Tap the cue ball for spin. Slide power up or down. Tap Strike to play.",21,paper);
            Print(new Rect(left+15,top+383,780,46),"Pinch for orbit. Tap a ball in orbit to centre the camera.",21,silver);
            if(Key(new Rect(left+15,top+468,304,58),"Classic table",false,Still&&!p.finished&&!p.response))Exit(true);
            if(Key(new Rect(left+331,top+468,459,58),"Back to table",true))settings=false;
        }
        void OnGUI()
        {
            if(game==null||room==null||leaving)return;
            PrepareGui();
            var safe=Screen.safeArea;if(safe.height<=0||safe.width<=0)return;
            scale=Min(safe.width/1280f,safe.height/720f);
            x0=safe.x;y0=Screen.height-safe.yMax;width=safe.width/scale;height=safe.height/scale;
            var old=GUI.matrix;
            GUI.matrix=Matrix4x4.TRS(new Vector3(x0,y0,0),Quaternion.identity,new Vector3(scale,scale,1));
            Header(!stats&&!settings);
            if(stats||settings)
            {
                Box(new Rect(0,0,width,height),new Color(.003f,.011f,.023f,.52f));
                if(stats)Stats();else Options();
            }
            else if(p.response)Choice();
            else
            {
                if(Mine&&Aiming&&!paused)ManualBar();
                Toolbar();
            }
            GUI.matrix=old;
        }
    }
}
