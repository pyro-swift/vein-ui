param([string]$Stage,[ValidateSet("base","warp","d3d11")][string]$Lane)
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
$exe=Join-Path $Stage 'tick.exe';$proof=@{status='BLOCKED';lane=$Lane;runs=@();artifact=(Get-FileHash $exe).Hash.ToLower()}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Win {
 [StructLayout(LayoutKind.Sequential)] public struct RECT {public int L,T,R,B;}
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int hgt,uint flags);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h,uint msg,IntPtr w,IntPtr l);
 [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h,int n);
 [DllImport("kernel32.dll")] public static extern uint GetActiveProcessorCount(ushort group);
 [StructLayout(LayoutKind.Sequential)] public struct Mem {
 public uint cb,fault;public UIntPtr peak,ws,pagedPeak,paged,nonPagedPeak,nonPaged,page,peakPage,commit,privateWs;public ulong sharedCommit;
 }
 [DllImport("kernel32.dll",SetLastError=true)] static extern bool K32GetProcessMemoryInfo(IntPtr p,ref Mem m,uint cb);
 public static ulong? PrivateWS(IntPtr p) {var m=new Mem();m.cb=(uint)Marshal.SizeOf(typeof(Mem));return K32GetProcessMemoryInfo(p,ref m,m.cb)?(ulong?)m.privateWs.ToUInt64():null;}
 [DllImport("kernel32.dll")] static extern IntPtr OpenThread(uint access,bool inherit,uint tid);
 [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr t);
 [DllImport("ntdll.dll")] static extern int NtQueryInformationThread(IntPtr t,int kind,out IntPtr a,uint len,IntPtr ret);
 public static IntPtr ThreadStart(uint tid) {var t=OpenThread(0x40,false,tid);if(t==IntPtr.Zero)return IntPtr.Zero;try{IntPtr a;return NtQueryInformationThread(t,9,out a,(uint)IntPtr.Size,IntPtr.Zero)==0?a:IntPtr.Zero;}finally{CloseHandle(t);}}

}
'@
function Snap($p) {
 $p.Refresh(); if($p.HasExited){throw 'owned example exited early'}
 $threads=@{};foreach($t in $p.Threads){try{$threads[$t.Id.ToString()]=$t.TotalProcessorTime.TotalSeconds}catch{}}
 @{cpu=$p.TotalProcessorTime.TotalSeconds;wall=[Diagnostics.Stopwatch]::GetTimestamp();rss=$p.WorkingSet64;commit=$p.PrivateMemorySize64;private_ws=[Win]::PrivateWS($p.Handle);threads=$threads}
}
function MeasurePhase($p,$phase,$ui,$seconds=5) {
 $a=Snap $p;Start-Sleep -Seconds $seconds;$b=Snap $p
 $wall=($b.wall-$a.wall)/[Diagnostics.Stopwatch]::Frequency
 $delta=($b.cpu-$a.cpu)/$wall
 $ordered=@($b.threads.Keys | Where-Object {$a.threads.Contains($_)} | ForEach-Object {@{tid=$_;cores=($b.threads[$_]-$a.threads[$_])/$wall}} | Sort-Object -Property { $_.cores } -Descending)
 $hottest=if($ordered.Count){$ordered[0]}else{@{tid='';cores=0}}
 $module='unknown'
 if($hottest.tid){
  $addr=[Win]::ThreadStart([uint32]$hottest.tid).ToInt64()
  if($addr){foreach($m in $p.Modules){$baddr=$m.BaseAddress.ToInt64();if($addr -ge $baddr -and $addr -lt $baddr+$m.ModuleMemorySize){$module=$m.ModuleName;break}}}
 }
 $uiCore=if($a.threads.Contains($ui) -and $b.threads.Contains($ui)){($b.threads[$ui]-$a.threads[$ui])/$wall}else{$null}
 @{stage=$phase;seconds=$wall;one_core_percent=100*$delta;device_percent=100*$delta/[Win]::GetActiveProcessorCount(0xffff);ui_core_percent=100*$uiCore;hottest_core_percent=100*$hottest.cores;hottest_is_ui=($hottest.tid -eq $ui);hottest_module=$module;rss_mib=$b.rss/1MB;commit_mib=$b.commit/1MB;private_ws_mib=if($null -ne $b.private_ws){$b.private_ws/1MB}else{$null}}
}
function UIData($h) {
 $tree=[System.Windows.Automation.AutomationElement]::FromHandle($h)
 if(!$tree){throw 'No owned accessible root'}
 $items=$tree.FindAll([System.Windows.Automation.TreeScope]::Descendants,[System.Windows.Automation.Condition]::TrueCondition)
 $count=$null;$button=$null
 foreach($item in $items){
   $label=$item.Current.Name
   if($label -match '^Accepted ticks: ([0-9]+)$'){$count=[int]$Matches[1]}
   if($label -eq 'Start probe' -or $label -eq 'Pause probe'){$button=$item}
 }
 if($null -eq $count -or $null -eq $button){throw 'Own widget and tick witness missing'}
 @{count=$count;button=$button;action=$button.Current.Name}
}
function ToggleProbe($h,$label) {
 $x=UIData $h
 if($x.action -ne $label){throw 'Owned control state not expected'}
 $pattern=$null
 if(!$x.button.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)){throw 'Own button cannot invoke'}
 $pattern.Invoke()
}
$p=$null
try{
 Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
 Remove-Item Env:BLOOD_UI_PREFER_WARP,Env:BLOOD_UI_FORCE_WARP -ErrorAction SilentlyContinue
 if($Lane -eq "warp"){$env:BLOOD_UI_FORCE_WARP="1"}
 $stderr=Join-Path $Stage 'stderr.txt'
 $stdout=Join-Path $Stage 'stdout.txt'
 $p=Start-Process $exe -PassThru -RedirectStandardError $stderr -RedirectStandardOutput $stdout;$null=$p.Handle
 $until=[DateTime]::UtcNow.AddSeconds(15);$h=[IntPtr]0
 do {Start-Sleep -Milliseconds 100;$p.Refresh();if($p.HasExited){throw 'example failed to launch'};$h=$p.MainWindowHandle}while (($h -eq 0 -or ![Win]::IsWindowVisible($h)) -and [DateTime]::UtcNow -lt $until)
 [uint32]$owner=0;$ui=[Win]::GetWindowThreadProcessId($h,[ref]$owner).ToString()
 if($owner -ne $p.Id -or ![Win]::IsWindowVisible($h)){throw 'No visible own window'}
 $r=New-Object Win+RECT;$w=New-Object Win+RECT
 $null=[Win]::GetClientRect($h,[ref]$r);$null=[Win]::GetWindowRect($h,[ref]$w)
 $outerW=960+$w.R-$w.L-$r.R;$outerH=680+$w.B-$w.T-$r.B
 $null=[Win]::SetWindowPos($h,[IntPtr]0,0,0,$outerW,$outerH,0x16)
 Start-Sleep -Seconds 1
 $null=[Win]::GetClientRect($h,[ref]$r)
 if($r.R -ne 960 -or $r.B -ne 680){throw "Own client geometry mismatch: $($r.R)x$($r.B)"}
 $proof.client_width=$r.R;$proof.client_height=$r.B

 ToggleProbe $h 'Start probe';Start-Sleep -Seconds 2
 $before=UIData $h
 if($before.action -ne 'Pause probe' -or $before.count -lt 1){throw 'No initial UIA-observed tick'}
 $live=MeasurePhase $p 'live_1Hz' $ui 12
 $after=UIData $h
 $live.ticks=$after.count-$before.count
 if($live.ticks -lt 10 -or $live.ticks -gt 14){throw '1 Hz UIA-observed count out of range'}
 ToggleProbe $h 'Pause probe'; Start-Sleep -Seconds 1
 $pauseBefore=UIData $h;$pause=MeasurePhase $p 'paused_visible' $ui 5;$pauseAfter=UIData $h;$pause.ticks=$pauseAfter.count-$pauseBefore.count
 if($pauseAfter.action -ne 'Start probe' -or $pause.ticks -ne 0){throw 'Pause witness did not hold'}
 $proof.runs=@($live,$pause)
 $null=$p.CloseMainWindow();if(!$p.WaitForExit(5000)){throw 'Owned app did not close'}
 if($Lane -eq 'd3d11'){
   $driver=[IO.File]::ReadAllText($stderr)
   $adapter=[regex]::Match($driver,'OWN_D3D11_ADAPTER vendor=1002 device=([0-9a-f]+) warp=0')
   if(!$adapter.Success -or $driver -match 'software_warp=1'){throw 'D3D11 AMD hardware vendor witness unavailable'}
   $proof.hardware="AMD hardware, WARP=0"
 }
 $proof.exit=$p.ExitCode
 $proof.artifact_after=(Get-FileHash $exe).Hash.ToLower()
 if($proof.exit -ne 0 -or $proof.artifact -ne $proof.artifact_after){throw 'exit or artifact integrity failure'}
 $proof.status='COMPLETE_DIAGNOSTIC'

}catch{$proof.error=$_.Exception.Message}
finally{if($p -and !$p.HasExited){$p.Kill();$p.WaitForExit()};$proof|ConvertTo-Json -Depth 8 -Compress|Set-Content -Encoding UTF8 (Join-Path $Stage 'proof.json')}

if($proof.status -eq 'COMPLETE_DIAGNOSTIC'){exit 0}
exit 2
