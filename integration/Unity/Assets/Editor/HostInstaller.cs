using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Xml.Linq;

namespace LeagueManager
{
    // This class is also run outside the editor by the Android host integration test.
    public static class HostInstaller
    {
        static readonly XNamespace A = "http://schemas.android.com/apk/res/android";
        const string UnityActivity = "com.unity3d.player.UnityPlayerActivity";
        const string ClubActivity = "com.mkolonias.snooker.CareerActivity";

        public static string VerifyPackage(string path)
        {
            if (!string.Equals(Path.GetExtension(path), ".apk", StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("Expected an APK. Disable Android App Bundle and project export.");
            using (var apk = ZipFile.OpenRead(path))
            {
                foreach (string entry in new[] {
                    "AndroidManifest.xml", "classes.dex",
                    "lib/arm64-v8a/libunity.so", "lib/arm64-v8a/libil2cpp.so", "lib/arm64-v8a/libgodot_android.so",
                    "assets/project.binary", "assets/.godot/uid_cache.bin", "assets/table_port.gdc",
                    "assets/"+(Snooker.App.Promoter?"promoter.gdc":"career_state.gdc"),
                    "assets/real_roster.gdc", "assets/main.gdc", "assets/table_sim.gdc"
                })
                {
                    var item = apk.GetEntry(entry);
                    if (item == null || item.Length <= (entry.EndsWith(".so") ? 10000 : 0))
                        throw new InvalidDataException("Missing or incomplete Android package entry " + entry);
                }
                if (!apk.Entries.Any(e => e.FullName.StartsWith("assets/bin/Data/", StringComparison.Ordinal) && e.Length > 0))
                    throw new InvalidDataException("Unity player data is absent.");
            }
            using (var input = File.OpenRead(path))
            using (var sha = SHA256.Create())
                return BitConverter.ToString(sha.ComputeHash(input)).Replace("-", "").ToLowerInvariant();
        }

        public static void Install(string unityLibrary, string project)
        {
            string root = Directory.GetParent(Path.GetFullPath(unityLibrary).TrimEnd(Path.DirectorySeparatorChar)).FullName;
            string host = Path.Combine(project, "Host");
            string app = Path.Combine(root, "launcher");
            string source = Path.Combine(app, "src", "main");
            string archive = Path.Combine(host, "game.zip");
            if (!File.Exists(archive)) throw new FileNotFoundException("Missing Godot export. Run integration/prepare.sh first.", archive);
            var unityManifest = Path.Combine(unityLibrary, "src", "main", "AndroidManifest.xml");
            var appManifest = Path.Combine(source, "AndroidManifest.xml");
            bool found = false;
            foreach (string file in new [] { unityManifest, appManifest })
            {
                var xml = XDocument.Load(file);
                var application = xml.Root.Element("application");
                if (application == null) throw new InvalidDataException("Missing application in " + file);
                foreach (var activity in application.Elements("activity").ToList())
                {
                    string name = (string)activity.Attribute(A+"name");
                    if (name == ClubActivity) { activity.Remove(); continue; }
                    if (name != UnityActivity) continue;
                    found = true;
                    activity.Elements("intent-filter").Remove();
                    activity.SetAttributeValue(A+"exported", "false");
                    activity.SetAttributeValue(A+"launchMode","standard");
                    activity.SetAttributeValue(A+"process",":match");
                    activity.SetAttributeValue(A+"enableOnBackInvokedCallback","false");
                    activity.SetAttributeValue(A+"screenOrientation","sensorLandscape");
                    activity.SetAttributeValue(A+"taskAffinity", null);
                }
                if (file == appManifest)
                {
                    var extra = XDocument.Load(Path.Combine(host,"host.xml")).Root;
                    foreach (var node in extra.Elements())
                    {
                        application.Elements(node.Name).Where(x => (string)x.Attribute(A+"name") == (string)node.Attribute(A+"name")).Remove();
                        application.Add(new XElement(node));
                    }
                }
                using (var fileOut = new StreamWriter(file, false, new System.Text.UTF8Encoding(false))) xml.Save(fileOut);
            }
            if (!found) throw new InvalidDataException("Missing UnityPlayerActivity. Select Activity in Android player settings.");
            foreach(var file in Directory.GetFiles(Path.Combine(host,"java"), "*.java", SearchOption.AllDirectories))
            {
                string dest = Path.Combine(source, "java", "com", "mkolonias", "snooker", Path.GetFileName(file));
                Directory.CreateDirectory(Path.GetDirectoryName(dest));
                File.Copy(file, dest, true);
            }
            // Own a separate asset source set. Never remove Unity's generated data.
            string assets = Path.Combine(app, "tableAssets");
            if (Directory.Exists(assets)) Directory.Delete(assets, true);
            ZipFile.ExtractToDirectory(archive,assets);
            foreach(string path in new [] {"project.binary",".godot/uid_cache.bin","real_roster.gdc","main.gdc","table_port.gdc"})
                if (!File.Exists(Path.Combine(assets,path))) throw new InvalidDataException("Missing exported asset " + path);
            File.Copy(Path.Combine(host,"host.gradle"),Path.Combine(app,"host.gradle"),true);
            string build = Path.Combine(app, "build.gradle");
            const string include = "apply from: 'host.gradle'";
            if (!File.ReadAllText(build).Contains(include)) File.AppendAllText(build,"\n"+include+"\n");
            // Some shared build runners exhaust Maven Central's direct request limit.
            string mirror = "maven { url = uri('https://maven-central.storage-download.googleapis.com/maven2/') }";
            foreach (var script in new[] {"settings.gradle", "build.gradle"})
            {
                string path = Path.Combine(root,script);
                if (!File.Exists(path)) continue;
                string file = File.ReadAllText(path);
                if (file.Contains("mavenCentral()") && !file.Contains(mirror))
                    File.WriteAllText(path,file.Replace("mavenCentral()",mirror+"; mavenCentral()"));
            }
            var properties=Path.Combine(root,"gradle.properties");
            if (!File.Exists(properties) || !File.ReadAllLines(properties).Any(x => x.Trim().StartsWith("android.useAndroidX=")))
                File.AppendAllText(properties,"\nandroid.useAndroidX=true\n");
        }
    }
}
