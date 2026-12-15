using System;
using System.IO;
using System.Text.Json;
using System.Linq;
using Snooker;
using LeagueManager;
class Program
{
    static void Main(string[] args)
    {
        if(args.Length==1)
        {
            if(!ManagementExport.Ensure(args[0],Console.WriteLine) || ManagementExport.Ensure(args[0],Console.WriteLine))
                throw new Exception("Cold export or re-use failed");
            return;
        }
        Console.WriteLine(App.Title+" referee verified "+Standards.Verify());
        if(args.Length==0)return;
        var options=new JsonSerializerOptions{IncludeFields=true,IgnoreReadOnlyProperties=true};
        var fixture=JsonSerializer.Deserialize<Fixture>(File.ReadAllText(args[2]),options);
        if(fixture.promoter!=App.Promoter)throw new Exception("Wrong title");
        var m=new Match(fixture);
        var shot=m.PlanShot(false,true);
        if(!m.Start(shot))throw new Exception("Break-off failed");
        while(m.Table.Moving)m.Step();
        fixture.resume=JsonSerializer.Deserialize<Position>(JsonSerializer.Serialize(m.Save(),options),options);
        var second=new Match(fixture);
        second.FastForward(true);
        File.WriteAllText(args[3],JsonSerializer.Serialize(second.Save(),options));
        Console.WriteLine("Completed a real fixture from the manager after a break and a checkpoint.");
        var host=Path.GetFullPath(args[1]);
        var lib=Path.Combine(host,"unityLibrary");
        HostInstaller.Install(lib,args[0]);HostInstaller.Install(lib,args[0]);
        if(!File.Exists(Path.Combine(host,"launcher","tableAssets","main.gdc")))throw new Exception("Missing match source");
    }
}
