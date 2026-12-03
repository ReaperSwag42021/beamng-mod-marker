using System;
using System.Diagnostics;
using System.IO;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    private static void Main(string[] args)
    {
        try
        {
            string folder = AppDomain.CurrentDomain.BaseDirectory;
            string script = Path.Combine(folder, "Modmarkeerder.ps1");
            if (!File.Exists(script))
                throw new FileNotFoundException("Pak de hele ZIP uit en laat alle bestanden bij elkaar staan.");

            string arguments = "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File " + Quote(script);
            if (args.Length != 0)
            {
                if (args.Length != 2 || !string.Equals(args[0], "-UserFolder", StringComparison.OrdinalIgnoreCase))
                    throw new ArgumentException("Optioneel gebruik: BeamNG Modmarkeerder.exe -UserFolder <map>");
                arguments += " -UserFolder " + Quote(Path.GetFullPath(args[1]));
            }

            var start = new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                Arguments = arguments,
                WorkingDirectory = folder,
                UseShellExecute = false,
                CreateNoWindow = true,
                WindowStyle = ProcessWindowStyle.Hidden
            };
            using (Process child = Process.Start(start))
            {
                if (child == null)
                    throw new InvalidOperationException("Het Modmarkeerder-venster kon niet worden gestart.");
            }
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "BeamNG Modmarkeerder", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }

    private static string Quote(string value)
    {
        string escaped = Regex.Replace(value, @"(\\*)""", "$1$1\\\"");
        escaped = Regex.Replace(escaped, @"(\\+)$", "$1$1");
        return "\"" + escaped + "\"";
    }
}
