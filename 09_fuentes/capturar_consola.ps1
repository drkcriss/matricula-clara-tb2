# Matricula Clara | TB2 | Captura real de una consola que ejecuta un comando (por ejemplo, mongosh).
# Uso: capturar_consola.ps1 -Comando <linea de comando> -Directorio <carpeta de trabajo> -Salida <png>
#                           [-Ruta <carpeta que se agrega al PATH>] [-Columnas n] [-Filas n] [-Espera segundos]
# Abre una consola clasica (conhost) propia, ejecuta el comando con eco, captura SOLO esa ventana (PrintWindow)
# y cierra la consola que abrio. No captura el resto de la pantalla ni toca otras ventanas.
param(
    [Parameter(Mandatory = $true)][string]$Comando,
    [Parameter(Mandatory = $true)][string]$Directorio,
    [Parameter(Mandatory = $true)][string]$Salida,
    [string]$Ruta = '',
    [string]$TituloVentana = 'Matricula Clara',
    [int]$Columnas = 112,
    [int]$Filas = 22,
    [int]$Espera = 12
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class Consola {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    public delegate bool Enum(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] public static extern bool EnumWindows(Enum f, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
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
[Consola]::SetProcessDPIAware() | Out-Null
$titulo = 'MatriculaClara-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$lote = Join-Path $env:TEMP ($titulo + '.cmd')
$lineas = @('@echo off', 'chcp 65001 > nul', "title $titulo", "mode con: cols=$Columnas lines=$Filas", "cd /d `"$Directorio`"")
if ($Ruta) { $lineas += "set `"PATH=$Ruta;%PATH%`"" }
$lineas += @('prompt $G$S', 'cls', '@echo on', $Comando, '@echo off', "title $TituloVentana")
[System.IO.File]::WriteAllLines($lote, $lineas, (New-Object System.Text.UTF8Encoding $false))
$proc = Start-Process -FilePath "$env:SystemRoot\System32\conhost.exe" -ArgumentList "cmd.exe /k `"$lote`"" -PassThru
try {
    # El programa ejecutado puede cambiar el titulo, asi que la ventana se busca por el proceso cmd de esta consola.
    $limite = (Get-Date).AddSeconds(40)
    $h = [IntPtr]::Zero
    do {
        Start-Sleep -Milliseconds 500
        $hijo = Get-CimInstance Win32_Process -Filter "ParentProcessId=$($proc.Id) AND Name='cmd.exe'" | Select-Object -First 1
        if ($hijo) { $h = (Get-Process -Id $hijo.ProcessId).MainWindowHandle }
    } while ($h -eq [IntPtr]::Zero -and (Get-Date) -lt $limite)
    if ($h -eq [IntPtr]::Zero) { throw "No aparecio la ventana de la consola iniciada (proceso $($proc.Id))" }
    Start-Sleep -Seconds $Espera
    $r = New-Object Consola+RECT
    [Consola]::GetWindowRect($h, [ref]$r) | Out-Null
    $w = $r.R - $r.L; $alto = $r.B - $r.T
    $bmp = New-Object System.Drawing.Bitmap $w, $alto
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    $ok = [Consola]::PrintWindow($h, $hdc, 2)
    $g.ReleaseHdc($hdc); $g.Dispose()
    $bmp.Save($Salida, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    $idp = 0
    [Consola]::GetWindowThreadProcessId($h, [ref]$idp) | Out-Null
    Write-Output "captura=$ok tamano=${w}x${alto} proceso_ventana=$idp consola_iniciada=$($proc.Id)"
}
finally {
    # Se cierra solo la consola que este script abrio (y lo que se ejecuto dentro de ella).
    & "$env:SystemRoot\System32\taskkill.exe" /PID $proc.Id /T /F 2>$null | Out-Null
    Remove-Item -LiteralPath $lote -ErrorAction SilentlyContinue
}
