Shader "Snooker/Penumbra" {
 SubShader {
  Tags { "Queue"="Transparent" "RenderType"="Transparent" }
  Pass {
   Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
   CGPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #include "UnityCG.cginc"
   struct Out {float4 pos:SV_POSITION; float2 uv:TEXCOORD0;};
   Out vert(appdata_base v){ Out o;o.pos=UnityObjectToClipPos(v.vertex);o.uv=v.vertex.xz;return o; }
   float4 frag(Out i):SV_Target {
      float rr=dot(i.uv,i.uv);
      float a=exp(-19*rr)*.69+.367*exp(-4.89*rr);
      return float4(.009,.051,.035,a*saturate(2-rr*2));
   }
   ENDCG
  }
 }
}
