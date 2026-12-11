<#
Starts a Windows Flutter app for an agent without taking focus.

  launch_windows.ps1 -Exe app.exe -Info C:\tmp\bb_agent.json [-Mode min|noactivate]

The process is created with STARTF_USESHOWWINDOW. The Flutter runner's first
ShowWindow call (in its first-frame callback) then uses that value instead of
SW_SHOWNORMAL:
  min         SW_SHOWMINNOACTIVE (7): minimized, not activated, no focus change
  noactivate  SW_SHOWNOACTIVATE (4): at its normal rect, not activated
Prints the PID. Stop the app with: Stop-Process -Id <pid>
BB_AGENT is set to -Info for the child, which enables the bridge.
#>
param(
  [Parameter(Mandatory)][string]$Exe,
  [Parameter(Mandatory)][string]$Info,
  [ValidateSet('min', 'noactivate')][string]$Mode = 'min'
)
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class BbLaunch {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  public struct STARTUPINFO {
    public int cb; public string lpReserved, lpDesktop, lpTitle;
    public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
    public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
  }
  [StructLayout(LayoutKind.Sequential)]
  public struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
  [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  static extern bool CreateProcessW(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit,
    int flags, IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
  public static int Start(string exe, short show) {
    var si = new STARTUPINFO(); si.cb = Marshal.SizeOf(si);
    si.dwFlags = 1; si.wShowWindow = show;
    PROCESS_INFORMATION pi;
    if (!CreateProcessW(exe, "\"" + exe + "\"", IntPtr.Zero, IntPtr.Zero, false, 0, IntPtr.Zero,
        System.IO.Path.GetDirectoryName(exe), ref si, out pi)) throw new System.ComponentModel.Win32Exception();
    return pi.dwProcessId;
  }
}
'@
$env:BB_AGENT = $Info
Remove-Item -ErrorAction SilentlyContinue $Info
$show = if ($Mode -eq 'min') { 7 } else { 4 }
$procId = [BbLaunch]::Start((Resolve-Path $Exe).Path, $show)
Write-Output $procId
