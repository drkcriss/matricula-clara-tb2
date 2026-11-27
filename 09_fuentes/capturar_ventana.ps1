# Matricula Clara | TB2 | Captura real de la ventana de un programa lanzado por este mismo script.
# Uso: capturar_ventana.ps1 -Programa <exe> -Argumentos <texto> -Salida <png> -Titulo <texto del titulo de la ventana>
#                           [-Espera <segundos>] [-Ancho n] [-Alto n]
# Lanza el programa, busca su ventana por el titulo, espera, captura SOLO esa ventana (PrintWindow) y la cierra.
# No captura el resto de la pantalla.
param(
    [Parameter(Mandatory = $true)][string]$Programa,
    [string]$Argumentos = '',
    [Parameter(Mandatory = $true)][string]$Salida,
    [Parameter(Mandatory = $true)][string]$Titulo,
    [int]$Espera = 8,
    [int]$Ancho = 0,
    [int]$Alto = 0,
    [int]$EsperaVentana = 120
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class Ventana {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    public delegate bool Enum(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] public static extern bool EnumWindows(Enum f, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int alto, bool repintar);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    public static IntPtr Buscar(string texto) {
        IntPtr hallada = IntPtr.Zero;
        EnumWindows((h, p) => {
            var sb = new StringBuilder(512);
            GetWindowText(h, sb, 512);
            if (sb.ToString().IndexOf(texto, StringComparison.OrdinalIgnoreCase) >= 0) { hallada = h; return false; }
            return true;
        }, IntPtr.Zero);
        return hallada;
    }
}
'@
[Ventana]::SetProcessDPIAware() | Out-Null
if ([Ventana]::Buscar($Titulo) -ne [IntPtr]::Zero) { throw "Ya hay una ventana abierta con el titulo '$Titulo'; cierrela antes." }
$nombreProceso = [System.IO.Path]::GetFileNameWithoutExtension($Programa)
$antes = @(Get-Process -Name $nombreProceso -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
if ($Argumentos) { Start-Process -FilePath $Programa -ArgumentList $Argumentos | Out-Null } else { Start-Process -FilePath $Programa | Out-Null }
$limite = (Get-Date).AddSeconds($EsperaVentana)
do { Start-Sleep -Milliseconds 700; $h = [Ventana]::Buscar($Titulo) } while ($h -eq [IntPtr]::Zero -and (Get-Date) -lt $limite)
if ($h -eq [IntPtr]::Zero) { throw "No aparecio ninguna ventana con el titulo '$Titulo'" }
[Ventana]::ShowWindow($h, 1) | Out-Null
if ($Ancho -gt 0 -and $Alto -gt 0) { [Ventana]::MoveWindow($h, 40, 40, $Ancho, $Alto, $true) | Out-Null }
Start-Sleep -Seconds $Espera
# La primera ventana puede ser una pantalla de inicio: se vuelve a buscar la ventana definitiva.
$r = New-Object Ventana+RECT
$limite = (Get-Date).AddSeconds($EsperaVentana)
do {
    $h = [Ventana]::Buscar($Titulo)
    if ($h -ne [IntPtr]::Zero) { [Ventana]::GetWindowRect($h, [ref]$r) | Out-Null }
    $w = $r.R - $r.L; $alto = $r.B - $r.T
    if ($h -eq [IntPtr]::Zero -or $w -lt 300 -or $alto -lt 200) { Start-Sleep -Seconds 2; $w = 0 }
} while ($w -eq 0 -and (Get-Date) -lt $limite)
if ($w -eq 0) { throw "La ventana '$Titulo' no tiene un tamano valido" }
if ($Ancho -gt 0 -and $Alto -gt 0) {
    [Ventana]::ShowWindow($h, 1) | Out-Null
    [Ventana]::MoveWindow($h, 40, 40, $Ancho, $Alto, $true) | Out-Null
    Start-Sleep -Seconds 4
    [Ventana]::GetWindowRect($h, [ref]$r) | Out-Null
    $w = $r.R - $r.L; $alto = $r.B - $r.T
}
$bmp = New-Object System.Drawing.Bitmap $w, $alto
$g = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $g.GetHdc()
$ok = [Ventana]::PrintWindow($h, $hdc, 2)
$g.ReleaseHdc($hdc); $g.Dispose()
$bmp.Save($Salida, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
$idp = 0
[Ventana]::GetWindowThreadProcessId($h, [ref]$idp) | Out-Null
Write-Output "captura=$ok tamano=${w}x${alto} proceso=$idp"
# Se cierran solo los procesos que este script inicio (los que no existian antes de lanzarlo).
Get-Process -Name $nombreProceso -ErrorAction SilentlyContinue | Where-Object { $antes -notcontains $_.Id } | ForEach-Object { try { $_.CloseMainWindow() | Out-Null; if (-not $_.WaitForExit(6000)) { $_.Kill() } } catch {} }
