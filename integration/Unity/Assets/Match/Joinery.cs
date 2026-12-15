using UnityEngine;
using static UnityEngine.Mathf;
using static Snooker.Craft;

namespace Snooker
{
    internal static class Joinery
    {
        public const float L=PlanarTable.L,W=PlanarTable.W,R=PlanarTable.R;
        static readonly Color32 walnut=Tint(0x693622,2),ebony=Tint(0x301c19,2),brass=Tint(0xe4b963,3),
            leather=Tint(0x70422d,5),baize=Tint(0x13734b,6),ink=Tint(0x10171c),seam=Tint(0xd0ccb5,5);
        public static Craft Table(bool promoter)
        {
            var g=new Craft();
            // The six openings continue through the cloth, frame and rail mouldings.
            g.Quad(V(-L,0,-W),V(L,0,-W),V(L,0,W),V(-L,0,W),Tint(promoter?0x108854:0x0c9463,1));
            g.Box(V(-1.05f,.0003f,0),.0032f,.00045f,W*2, seam);
            g.Band(V(-1.05f,.0006f,0),.290f,.00325f,PI*.5f,PI,seam,68);
            foreach(float x in new[]{-1.05f,0,.89f,1.46f})
                g.Tube(V(x,0,0),V(x,.00091f,0),.005f,.005f,ink);
            for(int side=-1;side<=1;side+=2)
            {
                Rail(g,V(side*L,0,0),X*side,Z,W-.076f);
                for(int end=-1;end<=1;end+=2)
                    Rail(g,V((L*.5f-.006f)*end,0,W*side),Z*side,X,L*.5f-.071f);
                for(int j=-1;j<=1;j++)
                {
                    Vector3 p=V(j*L,0,side*W);
                    Pocket(g,p,j,side);
                }
                for(int i=0;i<4;i++)
                {
                    Vector3 p=V(-1.41f+i*.94f,-.864f,side*.662f);
                    float[] height={0,.041f,.062f,.113f,.171f,.248f,.32f,.368f,.397f,.43f,.50f,.588f,.641f,.747f};
                    float[] r={.111f,.111f,.099f,.079f,.111f,.065f,.061f,.081f,.094f,.087f,.068f,.105f,.108f,.11f};
                    for(int j=1;j<height.Length;j++)
                        g.Tube(p+Y*height[j-1],p+Y*height[j],r[j-1],r[j],j==1||j==9?brass:walnut,22,false);
                    for(int j=0;j<4;j++)
                    {
                        float y=j==0 ? .076f:j==1 ? .352f:j==2 ? .549f:.594f;
                        g.Rod(p+Y*y,p+Y*(y+.017f),j==1 ? .084f:.113f,j%2==0?brass:ebony,20);
                    }
                }
                g.Box(V(0,-.153f,side*.746f),3.256f,.223f,.127f,ebony);
                g.Box(V(0,-.206f,side*.815f),3.176f,.052f,.023f,walnut);
                g.Box(V(0,-.236f,side*.817f),3.127f,.006f,.015f,brass);
                g.Box(V(side*1.541f,-.157f,0),.15f,.221f,1.51f,walnut);
            }
            return g;
        }
        static void Rail(Craft g,Vector3 centre,Vector3 outward,Vector3 along,float half)
        {
            float angle=along.x==1?0:PI/2;
            void Strip(float d,float y,float width,float height,Color32 material)
            {
                g.Box(centre+outward*d+Y*y,half*2,height,width,material,angle);
            }
            Strip(.069f,-.054f,.138f,.165f,walnut);
            Strip(.069f,-.134f,.112f,.035f,ebony);
            Strip(.142f,-.014f,.0095f,.018f,brass);
            Strip(.076f,.032f,.13f,.012f,ebony);
            Strip(.087f,.043f,.088f,.011f,walnut);
            Strip(.059f,.049f,.002f,.002f,brass);
            Strip(.127f,.049f,.003f,.002f,brass);
            var u=centre+outward*.137f+Y*.037f;
            g.Rod(u-along*half,u+along*half,.01f,walnut);
            // Cushion nose, rounded top and a short return around each jaw.
            Vector3 head=centre+Y*.033f;
            g.Rod(head-along*half,head+along*half,.0068f,baize);
            Strip(.024f,.025f,.039f,.041f,baize);
            var a=head-along*half;var b=head+along*half;
            g.Quad(a,b,b+outward*.024f+Y*.013f,a+outward*.024f+Y*.013f,baize);
            for(int end=-1;end<=1;end+=2)
            {
                var j=head+along*(half*end);
                g.Rod(j,j+outward*.047f+along*(.018f*end),.009f,baize);
            }
            for(int j=-2;j<=2;j++)
            {
                var q=centre+outward*.09f+along*(j*half*.375f)+Y*.0495f;
                g.Quad(q-along*.016f,q+outward*.0078f,q+along*.016f,q-outward*.0078f,j==0?brass:seam);
            }
        }
        static void Pocket(Craft g,Vector3 p,int j,int side)
        {
            Color32 black=Tint(0x080809),lining=Tint(0x241815,5);
            g.Tube(p-Y*.16f,p-Y*.002f,.046f,.059f,lining,32,false);
            g.Tube(p-Y*.16f,p-Y*.154f,.054f,.054f,black,32);
            g.Band(p+Y*.0012f,.058f,.005f,0,2*PI,black);
            var outward=V(j,0,side).normalized;
            float mid=Atan2(outward.z,outward.x),theta=j==0?PI:PI*1.46f;
            var start=Ring(mid-theta*.5f);
            for(int k=1;k<=28;k++)
            {
                var end=Ring(mid-theta*.5f+theta*k/28f);
                var a=p+start*.078f;var b=p+end*.078f;
                g.Rod(a+Y*.026f,b+Y*.026f,.018f,leather,8);
                g.Rod(a+Y*.043f,b+Y*.043f,.0018f,seam,5);
                g.Rod(a+start*.051f+Y*.009f,b+end*.051f+Y*.009f,.023f,brass,8);
                g.Quad(a+Y*.033f,b+Y*.033f,b+end*.057f+Y*.027f,a+start*.057f+Y*.027f,leather);
                g.Quad(a+start*.057f+Y*.02f,b+end*.057f+Y*.02f,b+end*.057f-Y*.063f,a+start*.057f-Y*.063f,ebony);
                start=end;
            }
            for(int k=0;k<12;k++)
            {
                float t=k*PI/6;
                foreach(float d in new[]{.72f,-.72f})
                    g.Rod(p+Ring(t)*.052f-Y*.062f,p+Ring(t+d)*.052f-Y*.206f,.00171f,seam,5);
            }
        }
        public static Craft Cue()
        {
            var g=new Craft();
            // Local +Z points into the cue ball. Origin is the leather tip.
            void Section(float a,float b,float x,float y,Color32 col)=>g.Tube(-Z*a,-Z*b,x,y,col,22);
            Section(0,.004f,.0047f,.0053f,Tint(0x22628d,5));
            Section(.004f,.014f,.0053f,.0054f,brass);
            Section(.014f,.892f,.0054f,.0109f,Tint(0xd49d61,8));
            Section(.892f,1.176f,.0109f,.0131f,ebony);
            Section(1.176f,1.196f,.0131f,.0131f,brass);
            Section(1.196f,1.452f,.0131f,.0151f,walnut);
            Section(1.452f,1.46f,.0151f,.0151f,ink);
            for(int k=0;k<4;k++)
            {
                Vector3 side=V(Sin(k*PI/2),Cos(k*PI/2),0);
                g.Tube(-Z*.674f+side*.0097f,-Z*.951f+side*.01f,.00012f,.0041f,ebony,9);
            }
            return g;
        }
    }
}
