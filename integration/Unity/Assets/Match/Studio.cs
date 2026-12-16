using System.Collections.Generic;
using UnityEngine;
using static UnityEngine.Mathf;
using static Snooker.Craft;

namespace Snooker
{
    internal sealed class Studio
    {
        public readonly Camera eye;
        public readonly Cinema cinema;
        readonly Transform root,cue,lower,backdrop;
        readonly Transform[] orbs=new Transform[22], shade=new Transform[22];
        readonly Vector3[] prev=new Vector3[22];
        readonly float[] sink=new float[22];
        readonly bool[] shown=new bool[22];
        readonly LineRenderer[] beams=new LineRenderer[8];
        readonly List<Object> owned=new List<Object>();
        static readonly int[] enamel={0xfff6dd,0xd80929,0xffcb13,0x048244,0x8e451c,0x074ce2,0xfa7ea7,0x090b10};
        public static Color Paint(int v)=>RGB(enamel[v]);
        public enum View { Television, Overhead, Cue, Orbit, Director }
        public View Current {get;private set;}
        public float pitch=39,yaw=-24,range=3.91f;
        Vector3 orbitAt=Vector3.zero;
        const float R=PlanarTable.R;
        public int Triangles{get;private set;}
        public int[] totals=new int[4];
        Material Material(string name)
        {
            var s=Resources.Load<Shader>(name);
            if(!s)throw new System.Exception("Missing shader " + name);
            var m=new Material(s);owned.Add(m);return m;
        }
        Mesh Bake(Craft shape,string name)
        {
            var mesh=shape.Bake(name);
            owned.Add(mesh);
            Triangles+=(int)mesh.GetIndexCount(0)/3;
            return mesh;
        }
        public Studio(Transform parent,Match live)
        {
            root=new GameObject("Match theatre").transform;root.SetParent(parent,false);
            var lens=new GameObject("Camera");lens.transform.SetParent(root,false);
            eye=lens.AddComponent<Camera>(); eye.clearFlags=CameraClearFlags.SolidColor;
            eye.nearClipPlane=.017f;eye.farClipPlane=33;eye.allowHDR=false;
            eye.backgroundColor=RGB(0x090d16);eye.allowMSAA=true;
            cinema=lens.AddComponent<Cinema>();cinema.lens=Material("Broadcast");
            if(Application.isPlaying)lens.AddComponent<AudioListener>();
            Material m=Material("House");
            void Add(Craft shape,string name)=>PutMesh(root,Bake(shape,name),m,name);
            Add(Joinery.Table(live.F.promoter),"Hand-finished table");
            int table=Triangles;
            Add(Theatre.Hall(live.F.promoter),"Gallery");
            int room=Triangles-table;
            backdrop=PutMesh(root,Bake(Theatre.Crowd(live.F.promoter),"Seats and audience"),m,"Stands");
            int audience=Triangles-room-table;
            cue=PutMesh(root,Bake(Joinery.Cue(),"Cue"),m,"Ash cue");
            var ivory=new Craft();ivory.Sphere(Vector3.zero,Vector3.one*R,Tint(0xffffff),36,23);
            Mesh ball=Bake(ivory,"Polished phenolic");
            // A circular contact mesh cannot expose rectangular shadow corners.
            var plate=new Craft();plate.Band(Vector3.zero,0,1,0,2*PI,Tint(0),48);
            Mesh umbra=Bake(plate,"Contact");
            var shadow=Material("Penumbra");
            var paint=new Material[8];
            for(int j=0;j<8;j++){paint[j]=Material("Ivory");paint[j].SetColor("_Pigment",Paint(j));}
            for(int i=0;i<22;i++)
            {
                orbs[i]=PutMesh(root,ball,paint[live.B[i].value],"Ball "+i);
                shade[i]=PutMesh(root,umbra,shadow,"Contact "+i);shade[i].localScale=V(.077f,1,.065f);
            }
            lower=PutMesh(root,umbra,shadow,"Under table");
            lower.localPosition=-Y*.851f;lower.localScale=V(3.77f,1,2.4f);
            totals=new[]{table,room,audience,Triangles+21*(int)(ball.GetIndexCount(0)/3)};
            for(int j=0;j<beams.Length;j++)
            {
                var obj=new GameObject("Sight "+j);
                obj.transform.SetParent(root,false);
                var b=obj.AddComponent<LineRenderer>();var mat=Material("Guide");
                mat.SetColor("_Ink",j%2==0?new Color(.01f,.019f,.04f,.885f):j==3?RGB(0xffc15d):j==5?RGB(0x38f4fd):RGB(0xffffef));
                b.sharedMaterial=mat;b.numCapVertices=5;b.numCornerVertices=4;
                b.shadowCastingMode=UnityEngine.Rendering.ShadowCastingMode.Off;
                b.receiveShadows=false;b.useWorldSpace=true;b.enabled=false;beams[j]=b;
            }
            Sync(live.Table,0,true);
        }
        public void Dispose()
        {
            foreach(var o in owned)if(o){if(Application.isPlaying)Object.Destroy(o);else Object.DestroyImmediate(o);}
            if(root){if(Application.isPlaying)Object.Destroy(root.gameObject);else Object.DestroyImmediate(root.gameObject);}
        }
        public void Sync(PlanarTable table,float dt,bool reset=false)
        {
            for(int i=0;i<22;i++)
            {
                var b=table.Balls[i];var orb=orbs[i];var under=shade[i];
                if(b.live)
                {
                    Vector3 q=At(b.Position,R);
                    var d=q-prev[i];
                    if(!reset&&shown[i]&&d.sqrMagnitude>.00000001f && d.sqrMagnitude<.25f)
                        orb.Rotate(Vector3.Cross(Y,d),Rad2Deg*d.magnitude/R,Space.World);
                    prev[i]=q;orb.localPosition=q;
                    under.localPosition=V(q.x+.0018f,.00148f,q.z+.0024f);
                    if(!shown[i]||reset){orb.gameObject.SetActive(true);under.gameObject.SetActive(true);}
                    shown[i]=true;sink[i]=0;
                }
                else
                {
                    if(shown[i]&&!reset){sink[i]=.204f;under.gameObject.SetActive(false);}
                    if(reset){sink[i]=0;under.gameObject.SetActive(false);}
                    shown[i]=false;sink[i]=Max(0,sink[i]-dt);
                    if(sink[i]>0)
                    {
                        float u=1-sink[i]/.204f;
                        Vector3 target=At(b.Position,R);
                        foreach(var hole in table.Pockets)if((hole-b.Position).sqrMagnitude<.02f)target=At(hole,R);
                        orb.localPosition=Vector3.Lerp(prev[i],target,Min(1,u*2))-Y*(u*u*.178f);
                    }
                    else if(orb.gameObject.activeSelf)orb.gameObject.SetActive(false);
                }
            }
        }
        void Ray(int id,Vector3 a,Vector3 b,float scale)
        {
            Vector3 offset=Y*.0012f;
            for(int i=0;i<2;i++)
            {
                var line=beams[id*2+i];
                line.enabled=(a-b).sqrMagnitude>.000001f;
                line.startWidth=line.endWidth=(i==0 ? .014f:.0063f)*scale;
                line.sortingOrder=2*id+i;line.positionCount=2;
                line.SetPosition(0,a+i*offset);line.SetPosition(1,b+i*offset);
            }
        }
        public void Sight(PlanarTable table,Stroke shot,bool show,bool guides,float draw)
        {
            cue.gameObject.SetActive(show);
            foreach(var b in beams)b.enabled=false;
            if(!show)return;
            var white=At(table.Balls[0].Position,R);
            var direction=At(shot.direction).normalized;
            var tip=white-direction*(R+.018f+draw)+Vector3.Cross(Y,direction)*(.017f*shot.side)+Y*(shot.follow*.017f);
            float slope=.048f;
            for(int i=1;i<22;i++)if(table.Balls[i].live)
            {
                Vector3 v=At(table.Balls[i].Position,R)-tip;
                float back=Vector3.Dot(-direction,v);
                if(back>.02f && back<1.46f && (v+direction*back).magnitude<.044f)
                    slope=Max(slope,Min(.46f,.051f/back));
            }
            cue.position=tip;cue.rotation=Quaternion.LookRotation(direction-Y*slope,Y);
            if(!guides)return;
            float size=Current==View.Cue ? .54f:1;
            var a=table.Aim(shot.direction,shot.power,shot.follow,shot.side);
            var p=At(a.contact,R);
            Ray(0,white,p,size);
            if(a.target<0)return;
            Ray(1,At(a.objectStart,R),At(a.objectEnd,R),size);
            Ray(2,p,At(a.whiteEnd,R),size);
            for(int j=6;j<8;j++)
            {
                var ring=beams[j];ring.enabled=true;ring.positionCount=33;
                ring.startWidth=ring.endWidth=size*(j==6 ? .011f:.0046f);ring.sortingOrder=j;
                for(int l=0;l<=32;l++)ring.SetPosition(l,p+Ring(l*PI/16)*R);
            }
        }
        public void Set(View mode){Current=mode;orbitAt=Vector3.zero;}
        public void Rotate(float x,float y,float zoom)
        {
            Current=View.Orbit;yaw+=x;pitch=Clamp(pitch+y,8,86);range=Clamp(range*zoom,.48f,5.75f);
        }
        public void PointAt(V2 p){orbitAt=At(p,R);}
        public bool TablePoint(Vector2 screen,out V2 at)
        {
            var ray=eye.ScreenPointToRay(screen);
            at=V2.zero;
            if(Abs(ray.direction.y)<.00001f)return false;
            float t=(R-ray.origin.y)/ray.direction.y;
            if(t<0)return false;
            var p=ray.GetPoint(t);at=new V2(p.x,p.z);return true;
        }
        public void CameraFrame(PlanarTable board,V2 aim,bool manual,float dt,bool cut)
        {
            var white=At(board.Balls[0].Position,R);
            var d=At(aim).normalized;
            float fov=38;
            Vector3 target=Vector3.zero;
            var pos=V(0,3.54f,-2.712f);
            switch(Current)
            {
                case View.Overhead:pos=V(0,4.55f,-.0001f);fov=36;break;
                case View.Cue:
                    pos=white-d*.561f+Y*.133f;
                    target=white+d*.977f-Y*.015f;
                    fov=47;
                    break;
                case View.Orbit:
                    target=orbitAt;
                    pos=target-Quaternion.Euler(pitch,yaw,0)*Z*range;
                    break;
                case View.Director:
                    var focus=white;float moving=0;
                    for(int j=0;j<board.Balls.Count;j++)
                    {
                        var obj=board.Balls[j];float speed=obj.velocity.sqrMagnitude;
                        if(obj.live && speed>moving){moving=speed;focus=At(obj.Position,R);}
                    }
                    if(board.Moving)
                    {
                        target=Vector3.Lerp(white,focus,.76f);
                        pos=target+V(target.x>0?-.92f:.92f,1.05f,-1.62f);
                        fov=43;
                    }
                    else {target=white*.69f;pos=target+V(-.52f,1.69f,-2.41f);}
                    break;
            }
            bool broad=Current==View.Overhead||Current==View.Television;
            if(broad)
            {
                float aspect=Max(1,eye.aspect);
                fov=2*Rad2Deg*Atan(Tan(fov*Deg2Rad/2)*Max(1,1.84f/aspect));
                if(manual) {fov+=2;pos.x+=.145f;target.x+=.145f;}
            }
            float settle=cut||Current!=View.Director?1:1-Exp(-dt*5.87f);
            var rot=Quaternion.LookRotation(target-pos,Y);
            eye.transform.SetPositionAndRotation(Vector3.Lerp(eye.transform.position,pos,settle),Quaternion.Slerp(eye.transform.rotation,rot,settle));
            eye.fieldOfView=Lerp(eye.fieldOfView,fov,settle);
            bool hide=Current==View.Television||Current==View.Overhead;
            if(backdrop.gameObject.activeSelf==hide)backdrop.gameObject.SetActive(!hide);
        }
    }
}
