# hud agent: captures the races.rbxl Studio window (PrintWindow, PW_RENDERFULLCONTENT: ScreenGuis included, even
# when covered) into a PNG. Usage: powershell -File hud_shot.ps1 <out.png>
param([string]$Out)
Add-Type -AssemblyName System.Drawing
$cls = "HudShot" + [guid]::NewGuid().ToString("N")
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices; using System.Text;
public class $cls {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
  public struct RECT { public int L, T, R, B; }
}
"@
$found = [IntPtr]::Zero
$cb = [Type]$cls
$proc = { param($h, $l)
  $sb = New-Object System.Text.StringBuilder 512
  [void]$cb::GetWindowText($h, $sb, 512)
  $t = $sb.ToString()
  if ($cb::IsWindowVisible($h) -and $t.Contains("races.rbxl - Roblox Studio")) { $script:found = $h; return $false }
  return $true }
[void]$cb::EnumWindows($proc, [IntPtr]::Zero)
if ($found -eq [IntPtr]::Zero) { Write-Output "no races window"; exit 1 }
$r = New-Object "$cls+RECT"
[void]$cb::GetWindowRect($found, [ref]$r)
$w = $r.R - $r.L; $h = $r.B - $r.T
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp)
$dc = $g.GetHdc()
[void]$cb::PrintWindow($found, $dc, 2)
$g.ReleaseHdc($dc); $g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "saved $Out ${w}x${h}"
