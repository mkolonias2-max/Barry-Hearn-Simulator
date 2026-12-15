using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;

namespace LeagueManager
{
    // Use the Unity project path. Cloud's shell-hook working directory can be the
    // checkout root or the Unity subfolder depending on the builder.
    public static class ManagementExport
    {
        static bool Ready(string project)
        {
            string archive=Path.Combine(project,"Host","game.zip");
            if(!File.Exists(archive))return false;
            try
            {
                using(var zip=ZipFile.OpenRead(archive))
                    return zip.GetEntry("table_port.gdc")!=null &&
                        zip.GetEntry(Snooker.App.Promoter?"promoter.gdc":"career_state.gdc")!=null;
            }
            catch(InvalidDataException){return false;}
        }

        public static bool Ensure(string project, Action<string> log)
        {
            if (Ready(project)) return false;
            var scripts = Directory.GetParent(Path.GetFullPath(project)).FullName;
            var root = Directory.GetParent(scripts).FullName;
            bool windows = Path.DirectorySeparatorChar == '\\';
            var script = Path.Combine(scripts, windows ? "prepare-windows.ps1" : "prepare.sh");
            if (!File.Exists(script) || !File.Exists(Path.Combine(root,"project.godot")))
                throw new FileNotFoundException("The whole game repository must be checked out. Missing " + script + " or project.godot.");
            log("Preparing the Android management assets from the Unity pre-export method.");
            var info = new ProcessStartInfo {
                FileName = windows ? Path.Combine(Environment.SystemDirectory,"WindowsPowerShell","v1.0","powershell.exe") : "/bin/bash",
                Arguments = (windows ? "-NoProfile -NonInteractive -File " : "") + "\"" + script + "\"",
                WorkingDirectory = root,
                CreateNoWindow = true,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };
            using (var proc = Process.Start(info))
            {
                if (proc == null) throw new IOException("Could not start the management export.");
                var output = proc.StandardOutput.ReadToEndAsync();
                var error = proc.StandardError.ReadToEndAsync();
                if (!proc.WaitForExit(360000))
                {
                    proc.Kill();
                    throw new TimeoutException("Timed out preparing management data.");
                }
                string messages = output.GetAwaiter().GetResult() + "\n" + error.GetAwaiter().GetResult();
                if (proc.ExitCode != 0 || !Ready(project) || messages.Contains("SCRIPT ERROR") || messages.Contains("Parse Error"))
                {
                    string tail = messages.Substring(Math.Max(0,messages.Length - 3600));
                    throw new InvalidDataException($"Android management export failed (exit {proc.ExitCode}). {tail}");
                }
            }
            log("Prepared the Android management assets via Unity.");
            return true;
        }
    }
}
