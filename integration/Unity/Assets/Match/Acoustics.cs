using UnityEngine;
using static UnityEngine.Mathf;

namespace Snooker
{
    internal sealed class Acoustics
    {
        const int rate=24000;
        readonly AudioClip[] clips=new AudioClip[6];
        readonly AudioSource[] voices=new AudioSource[9];
        int next,frame,hits;
        float crowd;
        public bool Muted {get;private set;}
        public Acoustics(GameObject host)
        {
            for(int i=0;i<voices.Length;i++)
            {
                var a=host.AddComponent<AudioSource>();voices[i]=a;
                a.spatialBlend=0;a.playOnAwake=false;
            }
            for(int i=0;i<6;i++)clips[i]=Make(i);
            SetMute(PlayerPrefs.GetInt("table.silent",0)!=0);
            voices[8].clip=clips[5];voices[8].loop=true;voices[8].volume=.128f;voices[8].Play();
        }
        public void SetMute(bool quiet)
        {
            Muted=quiet;PlayerPrefs.SetInt("table.silent",quiet?1:0);
            foreach(var a in voices)a.mute=quiet;
        }
        AudioClip Make(int type)
        {
            var rng=new System.Random(184+type);
            int length=(int)(rate*(type==5?4:type==4?2.54f:type==2 ? .649f:.266f));
            var s=new float[length];
            float low=0;
            for(int i=0;i<length;i++)
            {
                float t=i/(float)rate;
                float r=(float)rng.NextDouble()*2-1;
                low=Lerp(low,r,.178f);
                float y=0;
                switch(type)
                {
                    case 0:y=.7f*Sin(t*2*PI*2321)*Exp(-t*258)+.28f*Sin(t*2*PI*3811)*Exp(-t*160)+r*Exp(-t*841);break;
                    case 1:y=(.68f*Sin(t*2*PI*157)+low*.92f)*Exp(-t*52);break;
                    case 2:y=(.43f*Sin(t*2*PI*213)+.73f*low)*Exp(-t*13);
                        if(t>.126f)y+=low*Exp(-(t-.126f)*23);break;
                    case 3:y=(Sin(t*2*PI*740)*.54f+r*.86f)*Exp(-t*131)+.27f*Sin(t*2*PI*291)*Exp(-t*31);break;
                    case 4:y=(low*.62f+r*.068f)*Min(1,t*3)*Min(1,2.54f-t);break;
                    case 5:y=(Sin(t*2*PI*62.5f)*.029f+low*.108f)*Min(1,t*9)*Min(1,(4-t)*9);break;
                }
                s[i]=y;
            }
            if(type==4)
            {
                for(int j=0;j<364;j++)
                {
                    int start=(int)(rng.NextDouble()*rate*2.35);
                    for(int i=0;i<680;i++)s[start+i]+=(float)(rng.NextDouble()-.5)*.406f*Exp(-i*.0071f)*Min(1,(length-start)/13054f);
                }
            }
            for(int i=0;i<length;i++)
                s[i]=Clamp((s[i]+(i>1418?s[i-1418]*.127f:0)+(i>2312?s[i-2312]*.075f:0))*Min(1,(length-i)*.003f),-1,1);
            var clip=AudioClip.Create("Theatre "+type,length,1,rate,false);clip.SetData(s,0);return clip;
        }
        public void Play(int kind,V2 p,float energy)
        {
            if(kind==4)crowd=1;
            if(Muted)return;
            if(frame!=Time.frameCount){frame=Time.frameCount;hits=0;}
            if(kind<2 && (energy<.11f||hits++>=3))return;
            var a=voices[next++%8];
            a.clip=clips[kind];a.pitch=kind==4?1:Clamp(.93f+.048f*energy,.95f,1.16f);
            a.panStereo=Clamp(p.x*.413f,-.79f,.79f);
            a.volume=kind==4 ? .477f:kind==2 ? .69f:Clamp(.171f+energy*.225f,.114f,.95f);
            a.Play();
        }
        public void Tick(float dt){crowd=Max(0,crowd-dt*.42f);Shader.SetGlobalFloat("_Applause",crowd);}
        public void Dispose(){foreach(var c in clips)if(c)Object.Destroy(c);}
    }
}
