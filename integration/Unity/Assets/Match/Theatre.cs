using UnityEngine;
using static UnityEngine.Mathf;
using static Snooker.Craft;

namespace Snooker
{
    internal static class Theatre
    {
        public static Craft Hall(bool promoter)
        {
            var g=new Craft();
            var carpet=Tint(promoter?0x4a1723:0x102e42,7);
            var brass=Tint(0xb88749,3);var wood=Tint(0x482523,2);var coal=Tint(0x10141b);
            var slate=Tint(0x1e2330);var bulb=Tint(0xffcf83,4);var amber=Tint(0xbb7329,4);
            var neon=Tint(promoter?0xee9658:0x46c9df,4);
            g.Box(V(0,-.911f,0),17,.09f,16,carpet);
            for(int j=0;j<3;j++)
            {
                float a=j*.061f;
                for(int s=-1;s<=1;s+=2)
                {
                    g.Box(V(0,-.861f,(2.75f+a)*s),7.4f+2*a,.007f,j==0 ? .019f:.006f,brass);
                    g.Box(V(s*(3.7f+a),-.861f,0),j==0 ? .019f:.006f,.007f,5.5f+2*a,brass);
                }
            }
            // Opposite rows of raked seating, lit stair nosings and inset panel lights.
            for(int side=-1;side<=1;side+=2)
            {
                for(int axis=0;axis<2;axis++)
                {
                    var n=axis==0?Z*side:X*side;
                    var tangent=axis==0?X:Z;
                    float a=axis==0?0:PI/2,length=axis==0?9.26f:7.15f;
                    Vector3 origin=n*(axis==0?3.56f:4.59f);
                    g.Box(origin-Y*.42f,length,.86f,.165f,wood,a);
                    g.Box(origin-n*.098f-Y*.399f,length,.62f,.063f,slate,a);
                    g.Box(origin+Y*.037f,length,.062f,.221f,brass,a);
                    g.Box(origin-n*.137f-Y*.069f,length,.018f,.018f,neon,a);
                    g.Box(origin-n*.123f-Y*.769f,length,.014f,.043f,amber,a);
                    for(int t=-4;t<=4;t++)
                    {
                        Vector3 spot=origin+tangent*(length*t/9f)-n*.145f-Y*.422f;
                        g.Box(spot,length/9-.061f,.524f,.025f,coal,a);
                        g.Box(spot-n*.017f,length/9-.069f,.456f,.013f,slate,a);
                        for(int k=-2;k<=2;k++)
                            g.Box(spot+tangent*(.048f*k)-n*.032f,.018f,.221f-.061f*Abs(k),.021f,Abs(k)==2?brass:bulb,a);
                    }
                    for(int row=0;row<5;row++)
                    {
                        Vector3 step=origin+n*(.47f+row*.697f)+Y*(-.416f+row*.405f);
                        g.Box(step,length+row*.62f,.42f,.71f,coal,a);
                        g.Box(step-n*.334f+Y*.19f,.81f,.024f,.043f,bulb,a);
                        g.Box(step+n*.086f+Y*.26f,.785f,.12f,.29f,slate,a);
                        g.Box(step-n*.058f+Y*.311f,.763f,.016f,.038f,amber,a);
                    }
                    Vector3 back=origin+n*3.86f;
                    g.Box(back+Y*2.85f,18,8,.35f,coal,a);
                    for(int j=-7;j<=7;j++)
                    {
                        Vector3 panel=back+tangent*(1.111f*j)-n*.206f;
                        g.Box(panel+Y*3.45f,.969f,5.36f,.118f,wood,a);
                        for(int k=-3;k<=3;k++)
                            g.Box(panel+Y*3.18f+tangent*(.119f*k)-n*.092f,.105f,5.214f,.095f,k%2==0?slate:coal,a);
                        var torch=panel+Y*3.34f-n*.23f;
                        g.Box(torch,.158f,1.46f,.129f,brass,a);
                        g.Box(torch-n*.079f,.078f,1.286f,.035f,j%2==0?bulb:neon,a);
                        for(int l=-1;l<=1;l+=2)
                            g.Box(torch+tangent*(l*.157f),.027f,.85f,.016f,amber,a);
                    }
                    for(int row=0;row<3;row++)
                        g.Box(back-n*.42f+Y*(5.1f+.24f*row),18,.035f,.023f,row==1?neon:brass,a);
                }
                // Low practical lights along the camera end of the player enclosure.
                for(int k=-3;k<=3;k++)
                {
                    var p=V(k*1.14f,-.816f,side*3.22f);
                    g.Box(p,.322f,.091f,.138f,coal);
                    g.Box(p+Y*.048f,.276f,.018f,.089f,k%3==0?bulb:neon);
                }
            }
            // Player chairs and drinks shelves sit inside the boards.
            for(int s=-1;s<=1;s+=2)
            {
                var chair=V(2.189f*s,-.498f,2.822f);
                g.Box(chair,.721f,.12f,.637f,wood);
                g.Box(chair+Y*.086f,.598f,.096f,.58f,Tint(0x6a2a27,5));
                g.Box(chair+Z*.285f+Y*.39f,.655f,.828f,.139f,Tint(0x542020,5));
                for(int i=-1;i<=1;i+=2)
                {
                    g.Box(chair+X*.342f*i+Y*.162f,.088f,.328f,.552f,wood);
                    g.Box(chair+X*.342f*i+Y*.334f,.088f,.022f,.552f,brass);
                    for(int j=-1;j<=1;j+=2)g.Box(chair+X*.309f*i+Z*(.218f*j)-Y*.211f,.067f,.391f,.069f,wood);
                }
                var stand=chair-X*.818f*s;
                g.Rod(stand-Y*.365f,stand+Y*.266f,.05f,brass);
                g.Rod(stand+Y*.241f,stand+Y*.288f,.29f,wood,24);
                g.Rod(stand+Y*.293f,stand+Y*.463f,.033f,Tint(0x628594,3),18);
            }
            return g;
        }
        public static Craft Crowd(bool promoter)
        {
            var g=new Craft();
            var rng=new System.Random(7643);
            int[] suits={0x242532,0x243b4d,0x60262c,0x3a3942,0x35384a,0x232627,0x113d44};
            int[] skin={0x9a6e57,0x7d4738,0x4f312a,0xc89671,0xab8063};
            Color32 seat=Tint(promoter?0x53212a:0x183952,5);
            for(int t=0;t<4;t++)
            {
                var n=Ring(t*PI*.5f);var d=Vector3.Cross(n,Y);
                int cols=t%2==1?8:6;
                for(int row=0;row<5;row++)
                for(int j=-cols;j<=cols;j++)
                {
                    if(j==0)continue;
                    var p=n*((t%2==1?4.03f:5.06f)+row*.697f)+Y*(.097f+row*.405f)+d*(j*.539f);
                    g.Box(p+n*.207f+Y*.182f,.155f,.611f,.464f,seat,t*PI/2);
                    if(rng.NextDouble()<.127)continue;
                    float h=(float)rng.NextDouble()*.16f;
                    var suit=Tint(suits[rng.Next(suits.Length)],5);
                    var head=p+Y*(.604f+h)-n*(.081f+.32f*h)+d*(.023f*Sin(j));
                    g.Sphere(p+Y*(.234f+h*.42f),V(.203f,.312f,.206f),suit,7,5);
                    g.Sphere(head,V(.11f,.144f,.112f),Tint(skin[rng.Next(skin.Length)],5),8,5);
                    g.Sphere(head+n*.039f+Y*.072f,V(.119f,.095f,.119f),Tint(rng.NextDouble()<.4?0x50342b:0x1c1517),7,4);
                    for(int k=-1;k<=1;k+=2)
                        g.Rod(p+d*(k*.166f)+Y*(.366f+h*.57f),p+d*(k*.179f)-n*.172f+Y*.108f,.066f,suit,5);
                }
            }
            return g;
        }
    }
}
