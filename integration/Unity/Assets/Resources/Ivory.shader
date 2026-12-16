Shader "Snooker/Ivory" {
 Properties { _Pigment("Pigment",Color)=(1,1,1,1) }
 SubShader {
 Tags { "DisableBatching"="True" }
 Pass {
  Cull Off
  CGPROGRAM
  #pragma target 3.0
  #pragma vertex vert
  #pragma fragment frag
  #include "UnityCG.cginc"
  float4 _Pigment;
  struct OutputData {float4 pos:SV_POSITION; float3 world:TEXCOORD0; float3 n:TEXCOORD1; float3 local:TEXCOORD2;};
  OutputData vert(appdata_base input)
  {
    OutputData o;o.pos=UnityObjectToClipPos(input.vertex);
    o.world=mul(unity_ObjectToWorld,input.vertex).xyz;o.n=UnityObjectToWorldNormal(input.normal);o.local=input.vertex.xyz/.02625;return o;
  }
  float4 frag(OutputData i):SV_Target
  {
    float3 n=normalize(i.n), v=normalize(_WorldSpaceCameraPos-i.world);
    float3 reflected=reflect(-v,n);
    float3 baseTone=_Pigment.rgb;
    float fres=pow(1-saturate(dot(n,v)),3);
    float illumination=.47+.47*saturate(n.y+.24)+.139*dot(n,normalize(float3(-.31,.84,-.32)));
    float3 rgb=baseTone*illumination;
    float3 hall=lerp(float3(.029,.21,.128),float3(.119,.141,.174),smoothstep(-.1,.12,reflected.y));
    rgb+=hall*(.24+.52*fres);
    rgb+=float3(.094,.098,.112)*fres;
    float2 panel=i.world.xz+reflected.xz*(1.59/max(.04,reflected.y));
    float glow=0;
    for(int k=-1;k<=1;k+=2){
        float2 delta=abs(panel-float2(0,k*.46));
        float d=max(delta.x/1.49,delta.y/.155);
        float edge=max(.044,min(.56,fwidth(d)*.81));
        float seg=smoothstep(.012,.065,abs(frac(panel.x*1.37)-.5));
        glow+=(1-smoothstep(1-edge,1+edge,d))*(.36+.64*seg)+.124*(1-smoothstep(.82,2.38,d));
    }
    float pin=pow(saturate(dot(reflected,normalize(float3(-.42,.74,-.45)))),84);
    rgb+=float3(.959,.99,1)*glow*.84*step(.01,reflected.y)+float3(1,.87,.71)*pin*.67;
    rgb+=baseTone*.012*sin(51*i.local.x+33*i.local.y);
    rgb*=.51+.49*smoothstep(-.974,-.38,n.y);
    return float4(rgb,1);
  }
  ENDCG
 }
 }
}
