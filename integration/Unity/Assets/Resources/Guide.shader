Shader "Snooker/Guide" {
 Properties { _Ink("Line colour",Color)=(1,1,1,1) }
 SubShader {
 Tags { "Queue"="Transparent+10" "RenderType"="Transparent" }
 Pass {
   Blend SrcAlpha OneMinusSrcAlpha ZWrite Off Cull Off
   CGPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #include "UnityCG.cginc"
   float4 _Ink;
   float4 vert(float4 p:POSITION):SV_POSITION{return UnityObjectToClipPos(p);}
   half4 frag():SV_Target{return _Ink;}
   ENDCG
 }
 }
}
