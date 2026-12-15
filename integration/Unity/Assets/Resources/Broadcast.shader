Shader "Snooker/Broadcast" {
 Properties { _MainTex("Scene",2D)="black" {} _Radiance("Glow",2D)="black" {} }
 CGINCLUDE
 #include "UnityCG.cginc"
 sampler2D _MainTex, _Radiance;
 float4 _MainTex_TexelSize;
 float2 _StepSize;
 half4 isolate(v2f_img q):SV_Target {
    half3 c=tex2D(_MainTex,q.uv).rgb;
    float l=max(c.r,max(c.g,c.b));
    return half4(c*smoothstep(.71,1.08,l),1);
 }
 half4 sweep(v2f_img q):SV_Target {
    float2 s=abs(_MainTex_TexelSize.xy)*_StepSize;
    half3 col=tex2D(_MainTex,q.uv).rgb*.22703;
    col+=(tex2D(_MainTex,q.uv+s*1.384615).rgb+tex2D(_MainTex,q.uv-s*1.384615).rgb)*.316216;
    col+=(tex2D(_MainTex,q.uv+s*3.230769).rgb+tex2D(_MainTex,q.uv-s*3.230769).rgb)*.07027;
    return half4(col,1);
 }
 half4 finish(v2f_img q):SV_Target {
    float2 uv=q.uv;
    half3 scene=tex2D(_MainTex,uv).rgb;
    #if UNITY_UV_STARTS_AT_TOP
    if (_MainTex_TexelSize.y<0) uv.y=1-uv.y;
    #endif
    half3 c=scene+tex2D(_Radiance,uv).rgb*.174;
    c=lerp(c,c/(1+c*.17),smoothstep(.59,1.47,c));
    float2 r=(uv-.5)*float2(1.3,1.18);
    c=saturate(c*1.065-.018);
    c*=1-.38*smoothstep(.14,.79,dot(r,r));
    return half4(c,1);
 }
 ENDCG
 SubShader {
  Cull Off ZWrite Off ZTest Always
  Pass {
   CGPROGRAM
   #pragma vertex vert_img
   #pragma fragment isolate
   ENDCG
  }
  Pass {
   CGPROGRAM
   #pragma vertex vert_img
   #pragma fragment sweep
   ENDCG
  }
  Pass {
   CGPROGRAM
   #pragma vertex vert_img
   #pragma fragment finish
   ENDCG
  }
 }
}
