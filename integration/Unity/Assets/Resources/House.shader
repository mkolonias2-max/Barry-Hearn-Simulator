Shader "Snooker/House" {
 SubShader {
 Pass {
   Cull Off
   CGPROGRAM
   #pragma target 3.0
   #pragma vertex vert
   #pragma fragment frag
   #include "UnityCG.cginc"
   struct InputData { float4 vertex:POSITION; float3 normal:NORMAL; float4 c:COLOR; };
   struct Raster { float4 vp:SV_POSITION; float3 p:TEXCOORD0; float3 n:TEXCOORD1; float4 dye:TEXCOORD2; };
   float _Applause;
   Raster vert(InputData v)
   {
     Raster o;
     float3 p=mul(unity_ObjectToWorld,v.vertex).xyz;
     o.p=p; o.n=UnityObjectToWorldNormal(v.normal); o.dye=v.c;
     o.dye.w=floor(v.c.a*255+.5);
     if(abs(p.x)>4.78 || abs(p.z)>3.74) {
       float sway=sin(4.2*p.x+3.1*p.z+_Time.y*1.35);
       if(o.dye.w==5)p.y+=.004*sway+_Applause*.027*sin(_Time.y*12.3+2*p.z+p.x);
     }
     o.vp=mul(UNITY_MATRIX_VP,float4(p,1));return o;
   }
   float grain(float2 v){
     float3 p=frac(float3(v.xyx)*float3(.1031,.1030,.0973));
     p+=dot(p,p.yzx+33.33);return frac((p.x+p.y)*p.z);
   }
   float4 frag(Raster i):SV_Target
   {
     float3 p=i.p;
     float3 normal=normalize(i.n);
     float3 view=normalize(_WorldSpaceCameraPos-p);
     if(dot(normal,view)<0)normal=-normal;
     float3 c=i.dye.rgb;
     float tag=i.dye.a;
     float2 corner=abs(p.xz)-float2(1.785,.89);
     float radius=length(float2(min(abs(p.x),abs(corner.x)),corner.y));
     if(tag==1) {
       clip(radius-.058);
       float rail=min(-corner.x,-corner.y);
       float falloff=saturate(1-.078*p.x*p.x-.117*p.z*p.z);
       float weave=grain(floor(p.xz*1129));
       float stripe=sin(p.x*48+p.z*.51)*.008;
       float nap=dot(view,normalize(float3(.16,.71,.44)));
       float k=(.894+.193*falloff+.057*nap+stripe+(weave-.5)*.064);
       k*=1-.39*exp(-rail*32);
       k*=.45+.55*smoothstep(.058,.093,radius);
       return float4(k*c+float3(.029,.039,.037)*pow(1-saturate(view.y),4),1);
     }
     float3 r=reflect(-view,normal);
     float facing=saturate(dot(normal,view));
     float fres=pow(1-facing,4);
     float3 light=normalize(float3(-.6,.931,-.26));
     float diffuse=.57+.38*saturate(dot(normal,light))+.19*saturate(normal.y);
     float shine=saturate(dot(normal,normalize(light+view)));
     float zone=max(abs(p.x)*.71,abs(p.z));
     float dim=smoothstep(1.6,4.87,zone);
     if(tag==2||tag==8)
     {
       float2 u=abs(p.z)>.877&&abs(p.x)<1.76 ? p.xz : p.zx;
       float rings=sin(327*u.y+3.7*sin(u.x*4)+19*p.y+sin(93*u.x)*.31);
       c*=.98+.11*rings+.055*(grain(floor(p.xz*830))-.5);
       c+=float3(1,.855,.69)*(.17*pow(shine,36)+fres*.21);
     }
     if(tag==3) {
       float env=smoothstep(.32,.43,r.y)-smoothstep(.80,.86,r.y);
       c*=.49+.43*normal.y+.47*env;
       c+=float3(1,.86,.623)*(.75*pow(shine,56)+.37*fres+.43*pow(abs(r.x),29));
     }
     if(tag==7) {
       float ao=smoothstep(.81,1.53,max(.58*abs(p.x),abs(p.z)));
       c*=.24+.69*ao+.023*sin(p.x*111)*sin(p.z*103);
     }
     if(tag==5||tag==6)c*=.952+.068*grain(floor(p.xz*1752+p.yy*53));
     if(tag==4)return float4(c*lerp(1.31,.84,dim),1);
     c*=diffuse;
     float spill=saturate(.51+.28*sin(p.x*5)+.22*cos(p.z*5));
     float3 mood=lerp(float3(.29,.386,.563),float3(.396,.332,.375),spill);
     c=lerp(c,c*mood+float3(.014,.019,.033),dim);
     c*=.86+.14*smoothstep(-.76,0,p.y);
     return float4(c,1);
   }
   ENDCG
 }
 }
}
