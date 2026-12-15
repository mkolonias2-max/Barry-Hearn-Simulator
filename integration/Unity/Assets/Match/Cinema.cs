using UnityEngine;
namespace Snooker
{
    [RequireComponent(typeof(Camera))]
    public sealed class Cinema : MonoBehaviour
    {
        public Material lens;
        public bool bloom = true;
        void OnRenderImage(RenderTexture source, RenderTexture destination)
        {
            if (!bloom || !lens || !lens.shader.isSupported)
            {
                Graphics.Blit(source,destination);
                return;
            }
            int width=Mathf.Max(1,source.width/4), height=Mathf.Max(1,source.height/4);
            var a=RenderTexture.GetTemporary(width,height,0,RenderTextureFormat.Default);
            var b=RenderTexture.GetTemporary(width,height,0,RenderTextureFormat.Default);
            a.filterMode=b.filterMode=FilterMode.Bilinear;
            Graphics.Blit(source,a,lens,0);
            lens.SetVector("_StepSize",new Vector4(1.5f,0,0,0));
            Graphics.Blit(a,b,lens,1);
            lens.SetVector("_StepSize",new Vector4(0,1.5f,0,0));
            Graphics.Blit(b,a,lens,1);
            lens.SetTexture("_Radiance",a);
            Graphics.Blit(source,destination,lens,2);
            RenderTexture.ReleaseTemporary(a); RenderTexture.ReleaseTemporary(b);
        }
    }
}
