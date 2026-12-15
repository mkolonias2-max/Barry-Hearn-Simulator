using System;
using System.IO;
using UnityEngine;
using UnityEditor;
using Snooker;
using UnityEditor.SceneManagement;

namespace LeagueManager
{
    public static class TableInspection
    {
        public static Texture2D Icon()
        {
            const string asset="Assets/CareerIcon.png";
            var icon=new Texture2D(512,512,TextureFormat.RGBA32,false);
            var texels=new Color32[512*512];
            Color trim=Craft.RGB(0xe4c080),navy=Craft.RGB(0x0b191f);
            Color tone=Craft.RGB(App.Promoter?0xb30c24:0x148b77);
            for(int y=0;y<512;y++)for(int x=0;x<512;x++)
            {
                float u=(x-255.5f)/256f,v=(y-255.5f)/256f;
                float r=Mathf.Sqrt(u*u+v*v);
                Color c=navy;
                if(r>.707f&&r<.734f||r>.763f&&r<.772f)c=trim;
                if(r<.559f)
                {
                    float z=Mathf.Sqrt(.559f*.559f-r*r);
                    c=tone*(.38f+z*1.25f+v*.63f-u*.41f);
                    if(Mathf.Abs(v-.32f)<.044f&&Mathf.Abs(u+.178f)<.171f)c=Color.white;
                }
                if(Mathf.Abs(v-u+.46f)<.039f&&u<.72f)c=trim;
                c.a=1;texels[y*512+x]=c;
            }
            icon.SetPixels32(texels);icon.Apply();File.WriteAllBytes(asset,icon.EncodeToPNG());
            UnityEngine.Object.DestroyImmediate(icon);
            AssetDatabase.ImportAsset(asset,ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate);
            var texture=AssetDatabase.LoadAssetAtPath<Texture2D>(asset);
            if(!texture)throw new IOException("Missing icon");
            return texture;
        }
        [MenuItem("Snooker/Run competition checks")]
        public static void Check()
        {
            Debug.Log(App.Title+" referee verified "+Standards.Verify());
            foreach(string name in new[]{"House","Ivory","Guide","Penumbra","Broadcast"})
            {
                var shader=Resources.Load<Shader>(name);
                if(!shader||ShaderUtil.ShaderHasError(shader))throw new Exception("Invalid shader "+name);
            }
            if(!Resources.Load<Font>("BarlowCondensed-SemiBold"))throw new Exception("Missing typeface");
            var host=new GameObject("Inspection");
            try
            {
                // Use the same public path as the player without adding a live audio listener.
                Debug.Log(App.Title+" studio verified "+MatchRoom.CheckArt(host.transform));
            }
            finally{UnityEngine.Object.DestroyImmediate(host);}
        }
        [MenuItem("Snooker/Open practice table")]
        public static void Show()
        {
            if(EditorApplication.isPlaying||!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())return;
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
            new GameObject(App.Title).AddComponent<MatchRoom>();
            EditorSceneManager.SaveScene(UnityEngine.SceneManagement.SceneManager.GetActiveScene(),"Assets/Match/Practice.unity");
            EditorApplication.isPlaying=true;
        }
    }
}
