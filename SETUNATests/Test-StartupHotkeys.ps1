param([Parameter(Mandatory)][string]$Executable)

# Run on a dedicated Windows test runner. No keyboard input is generated.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class SetunaHotkeyTest
{
    [DllImport("user32.dll")]
    public static extern bool UnregisterHotKey(IntPtr window, int id);
}
'@

$assembly = [Reflection.Assembly]::LoadFrom((Resolve-Path -LiteralPath $Executable).Path)
$formType = $assembly.GetType('SETUNA.Mainform', $true)
$apply = $formType.GetMethod('OptionApply', [Reflection.BindingFlags]'Instance, NonPublic')
$hotKeyId = $assembly.GetType('SETUNA.Main.HotKeyID', $true)
$form = [Activator]::CreateInstance($formType)
try {
    $form.TopMost = $false
    $form.optSetuna.Setuna.AppType = 'ResidentMode'
    $form.optSetuna.Setuna.ShowMainWindow = $false
    $form.optSetuna.ScrapHotKeyEnable = $true
    $form.optSetuna.ScrapHotKeys = [Windows.Forms.Keys[]]@(
        [Windows.Forms.Keys]'Control, Alt, Shift, F9'
        [Windows.Forms.Keys]'Control, Alt, Shift, F10'
    )
    $initialHandle = $form.Handle
    $residentHandle = [IntPtr]::Zero
    foreach ($phase in 'Startup', 'Apply again') {
        $apply.Invoke($form, $null)
        $handle = $form.Handle
        if ($form.Visible -or $form.ShowInTaskbar -or $handle -eq $initialHandle) {
            throw "$phase did not reproduce the switch to the hidden resident window."
        }
        if ($residentHandle -ne [IntPtr]::Zero -and $residentHandle -ne $handle) {
            throw 'Applying the same window settings changed the resident window handle.'
        }
        $residentHandle = $handle
        foreach ($name in 'Capture', 'Function1') {
            $id = [int][Enum]::Parse($hotKeyId, $name)
            if (![SetunaHotkeyTest]::UnregisterHotKey($handle, $id)) {
                throw "$phase did not register $name on the resident window."
            }
        }
        Write-Output "$phase registered both hotkeys on the resident window."
    }
} finally {
    $form.Dispose()
}
