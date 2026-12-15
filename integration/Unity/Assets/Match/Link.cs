using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using UnityEngine;

namespace Snooker
{
    internal static class Link
    {
#if UNITY_ANDROID && !UNITY_EDITOR
        const string Key="snooker.ticket";
        static string token,path;
        static AndroidJavaObject Activity()
        {
            using(var player=new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
                return player.GetStatic<AndroidJavaObject>("currentActivity");
        }
        public static Fixture Read()
        {
            using(var activity=Activity())
            using(var intent=activity.Call<AndroidJavaObject>("getIntent"))
            using(var source=activity.Call<AndroidJavaObject>("getCacheDir"))
            using(var destination=activity.Call<AndroidJavaObject>("getFilesDir"))
            {
                token=intent.Call<string>("getStringExtra",Key);
                if(token==null || !Regex.IsMatch(token,"^[0-9a-f]{32}\\z"))throw new InvalidDataException("Ticket");
                string file=Path.Combine(source.Call<string>("getAbsolutePath"),"snooker",token+".json");
                if(new FileInfo(file).Length>1000000)throw new InvalidDataException("Packet");
                var f=JsonUtility.FromJson<Fixture>(File.ReadAllText(file));
                if(f==null || f.ticket!=token || f.promoter!=App.Promoter)throw new InvalidDataException("Wrong match");
                string dir=Path.Combine(destination.Call<string>("getAbsolutePath"),"tables");
                Directory.CreateDirectory(dir);path=Path.Combine(dir,token+".json");
                f.Validate();return f;
            }
        }
        public static bool Save(Position p)
        {
            if(p.ticket!=token || path==null)return false;
            try
            {
                string temporary=path+".writing";
                File.WriteAllText(temporary,JsonUtility.ToJson(p),new UTF8Encoding(false));
                using(var os=new AndroidJavaClass("android.system.Os"))os.CallStatic("rename",temporary,path);
                return true;
            }
            catch(Exception e){Debug.LogException(e);return false;}
        }
        public static void Return(bool classic)
        {
            using(var activity=Activity())
                activity.Call("runOnUiThread",new AndroidJavaRunnable(()=>
                {
                    using(var a=Activity())
                    using(var result=new AndroidJavaObject("android.content.Intent"))
                    {
                        if(token!=null)using(var ignored=result.Call<AndroidJavaObject>("putExtra",Key,token)){}
                        a.Call("setResult",classic?1:-1,result);
                        a.Call("finish");
                    }
                }));
        }
#else
        public static Fixture Read()=>Standards.Sample(3,App.Promoter);
        public static bool Save(Position p)=>true;
        public static void Return(bool classic){Application.Quit();}
#endif
    }
}
