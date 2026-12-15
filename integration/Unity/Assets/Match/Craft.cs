using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using static UnityEngine.Mathf;

namespace Snooker
{
    // Geometry is built once, then batched by room, table, lights, cue and upholstery.
    // Metres. The cloth lies in XZ, baulk at -X. Ball centres sit 26.25 mm above it.
    public sealed class Craft
    {
        public readonly List<Vector3> v=new List<Vector3>(), n=new List<Vector3>();
        public readonly List<Color32> c=new List<Color32>();
        readonly List<int> idx=new List<int>();
        public readonly static Vector3 Y=Vector3.up,X=Vector3.right,Z=Vector3.forward;
        public static Vector3 V(float x,float y,float z)=>new Vector3(x,y,z);
        public static Vector3 At(V2 p,float y=0)=>V(p.x,y,p.y);
        public static Vector3 Ring(float a)=>V(Cos(a),0,Sin(a));
        public static Color32 Tint(int rgb,int finish=0,float gain=1)
        {
            return new Color32((byte)Min(255,(rgb>>16)*gain),(byte)Min(255,(rgb>>8&255)*gain),(byte)Min(255,(rgb&255)*gain),(byte)finish);
        }
        public static Color RGB(int rgb) {Color a=Tint(rgb);a.a=1;return a;}
        int Put(Vector3 p,Vector3 normal,Color32 col)
        {
            int k=v.Count;v.Add(p);n.Add(normal);c.Add(col);return k;
        }
        void Face(int a,int b,int d){ idx.Add(a);idx.Add(b);idx.Add(d); }
        public void Quad(Vector3 a,Vector3 b,Vector3 d,Vector3 e,Color32 col)
        {
            var normal=Vector3.Cross(b-a,d-a).normalized;
            int k=Put(a,normal,col);Put(b,normal,col);Put(d,normal,col);Put(e,normal,col);
            Face(k,k+1,k+2);Face(k,k+2,k+3);
        }
        public void Box(Vector3 p,float w,float h,float z,Color32 col,float yaw=0)
        {
            var u=Ring(yaw)*(.5f*w);var d=Ring(yaw+PI/2)*(.5f*z);var y=Y*(h*.5f);
            Quad(p-u-d+y,p+u-d+y,p+u+d+y,p-u+d+y,col);
            Quad(p-u-d-y,p+u-d-y,p+u+d-y,p-u+d-y,col);
            for(int i=-1;i<=1;i+=2)
            {
                var a=p+u*i;var b=p+d*i;
                Quad(a-d-y,a-d+y,a+d+y,a+d-y,col);Quad(b-u-y,b-u+y,b+u+y,b+u-y,col);
            }
        }
        public void Tube(Vector3 a,Vector3 b,float ra,float rb,Color32 col,int sides=12,bool caps=true)
        {
            var axis=(b-a).normalized;
            if(axis==Vector3.zero)return;
            var u=Vector3.Cross(axis,Abs(axis.y)>.96f?Z:Y).normalized;
            var w=Vector3.Cross(axis,u);
            int k=v.Count;
            int top=-1,bottom=-1;
            if(caps){top=Put(b,axis,col);bottom=Put(a,-axis,col);k=v.Count;}
            for(int i=0;i<=sides;i++)
            {
                float t=2*PI*i/sides;
                var r=u*Cos(t)+w*Sin(t);var normal=(r+axis*((ra-rb)/Vector3.Distance(a,b))).normalized;
                int j=Put(a+r*ra,normal,col);Put(b+r*rb,normal,col);
                if(i==0)continue;
                Face(j-2,j,j+1);Face(j-2,j+1,j-1);
                if(caps){ Face(top,j-1,j+1);Face(bottom,j,j-2); }
            }
        }
        public void Rod(Vector3 a,Vector3 b,float r,Color32 col,int count=10)=>Tube(a,b,r,r,col,count);
        public void Band(Vector3 p,float rad,float width,float start,float turn,Color32 col,int steps=42)
        {
            var first=Ring(start);
            for(int j=1;j<=steps;j++)
            {
                var last=Ring(start+turn*j/steps);
                Quad(p+first*rad,p+last*rad,p+last*(rad+width),p+first*(rad+width),col);
                first=last;
            }
        }
        public void Sphere(Vector3 p,Vector3 size,Color32 col,int width=20,int height=12)
        {
            int s=width+1;
            for(int row=0;row<=height;row++)
            {
                float t=PI*(row/(float)height-.5f);
                for(int j=0;j<=width;j++)
                {
                    Vector3 direction=Ring(2*PI*j/width)*Cos(t)+Y*Sin(t);
                    var normal=V(direction.x/size.x,direction.y/size.y,direction.z/size.z).normalized;
                    int i=Put(p+Vector3.Scale(size,direction),normal,col);
                    if(row*j>0){Face(i-s-1,i-1,i);Face(i-s-1,i,i-s);}
                }
            }
        }
        public Mesh Bake(string name)
        {
            var mesh=new Mesh{name=name};
            if(v.Count>65534)mesh.indexFormat=IndexFormat.UInt32;
            mesh.SetVertices(v);mesh.SetNormals(n);mesh.SetColors(c);mesh.SetTriangles(idx,0);
            mesh.RecalculateBounds();return mesh;
        }
        public static Transform PutMesh(Transform parent,Mesh mesh,Material mat,string label)
        {
            var o=new GameObject(label);
            o.transform.SetParent(parent,false);
            o.AddComponent<MeshFilter>().sharedMesh=mesh;
            var r=o.AddComponent<MeshRenderer>();r.sharedMaterial=mat;r.receiveShadows=false;r.shadowCastingMode=ShadowCastingMode.Off;
            r.lightProbeUsage=LightProbeUsage.Off;r.reflectionProbeUsage=ReflectionProbeUsage.Off;
            return o.transform;
        }
    }
}
