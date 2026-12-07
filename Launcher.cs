using System;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("BeamNG Mod Marker")]
[assembly: AssemblyProduct("BeamNG Mod Marker")]

internal static class Launcher
{
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SetCurrentProcessExplicitAppUserModelID(string appId);

    [STAThread]
    private static void Main(string[] args)
    {
        try
        {
            SetCurrentProcessExplicitAppUserModelID("BeamNGModMarker.Dashboard");
            string folder = AppDomain.CurrentDomain.BaseDirectory;
            string script = Path.Combine(folder, "Modmarkeerder.ps1");
            if (!File.Exists(script))
                throw new FileNotFoundException("Extract the entire ZIP and keep all the files together.");

            string userFolder = null;
            if (args.Length != 0)
            {
                if (args.Length != 2 || !string.Equals(args[0], "-UserFolder", StringComparison.OrdinalIgnoreCase))
                    throw new ArgumentException("Optional usage: BeamNG Mod Marker.exe -UserFolder <folder>");
                userFolder = Path.GetFullPath(args[1]);
            }

            var session = InitialSessionState.CreateDefault();
            session.ExecutionPolicy = Microsoft.PowerShell.ExecutionPolicy.Bypass;
            using (Runspace runspace = RunspaceFactory.CreateRunspace(session))
            using (PowerShell dashboard = PowerShell.Create())
            {
                // Host the WPF window in this executable so it owns the taskbar button.
                runspace.ApartmentState = ApartmentState.STA;
                runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
                runspace.Open();
                dashboard.Runspace = runspace;
                dashboard.AddCommand(script);
                if (userFolder != null)
                    dashboard.AddParameter("UserFolder", userFolder);
                dashboard.Invoke();
                if (dashboard.HadErrors && dashboard.Streams.Error.Count > 0)
                    throw new InvalidOperationException(dashboard.Streams.Error[0].ToString());
            }
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "BeamNG Mod Marker", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
