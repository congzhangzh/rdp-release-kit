# How long a wait of 1 ms really takes on this Windows, 100 of them in a row (Windows PowerShell 5.1, for its window):
# by the clock tick a program gets by itself; in a program with a window that asked for a clock of 1 ms, as SDL does
# (the kit's app), with the window shown, then minimised; and by a high resolution timer, minimised too. Prints four lines.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Namespace Kit -Name Waits -MemberDefinition @"
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern System.IntPtr CreateWaitableTimerExW(System.IntPtr a, string n, uint flags, uint access);
[DllImport("kernel32.dll", SetLastError = true)] static extern bool SetWaitableTimer(System.IntPtr t, ref long due, int period, System.IntPtr f, System.IntPtr x, bool resume);
[DllImport("kernel32.dll")] static extern uint WaitForSingleObject(System.IntPtr h, uint ms);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern System.IntPtr CreateEventW(System.IntPtr a, bool manual, bool set, string n);
[DllImport("winmm.dll")] public static extern uint timeBeginPeriod(uint ms);
public static double[] Times(bool precise) {
    System.IntPtr h = precise ? CreateWaitableTimerExW(System.IntPtr.Zero, null, 2, 0x1F0003) : CreateEventW(System.IntPtr.Zero, true, false, null);
    if (h == System.IntPtr.Zero) return new double[] { -1 };
    var all = new double[100];
    for (int i = 0; i < 100; i++) {
        var w = System.Diagnostics.Stopwatch.StartNew();
        long due = -10000;
        if (precise && !SetWaitableTimer(h, ref due, 0, System.IntPtr.Zero, System.IntPtr.Zero, false)) return new double[] { -2 };
        WaitForSingleObject(h, precise ? 1000u : 1u);
        all[i] = w.Elapsed.TotalMilliseconds;
    }
    System.Array.Sort(all);
    return all;
}
"@
function Line([string]$What, [bool]$Precise) {
    $t = [Kit.Waits]::Times($Precise)
    "a wait of 1 ms takes {0:N1} ms on average: {1} (shortest {2:N1}, a quarter up to {3:N1}, half up to {4:N1}, three quarters up to {5:N1}, longest {6:N1})" -f `
        ($t | Measure-Object -Average).Average, $What, $t[0], $t[[int]($t.Count / 4)], $t[[int]($t.Count / 2)], $t[[int]($t.Count * 3 / 4)], $t[-1]
}
function Idle([int]$Seconds) {
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 20 }
}
Line "the clock tick" $false
$form = New-Object System.Windows.Forms.Form
$form.Text = "clock-tick"; $form.TopMost = $true
$form.Show(); Idle 3
[void][Kit.Waits]::timeBeginPeriod(1)
Line "a clock of 1 ms asked for, the window shown" $false
$form.WindowState = "Minimized"; Idle 15
Line "a clock of 1 ms asked for, the window minimised for 15 s" $false
Line "a high resolution timer, the window minimised" $true
$form.Close()
