param([string]$Stage)
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
$exe=Join-Path $Stage 'counter.exe'
$proof=@{status='BLOCKED';sha=(Get-FileHash $exe).Hash.ToLower();witness=@{}}
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class OwnWin {
 [StructLayout(LayoutKind.Sequential)] public struct RECT {public int L,T,R,B;}
 [StructLayout(LayoutKind.Sequential)] public struct POINT {public int X,Y;}
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h,int cmd);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int hgt,uint flags);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h,uint msg,IntPtr w,IntPtr l);
 [DllImport("user32.dll")] public static extern bool ScreenToClient(IntPtr h,ref POINT p);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
'@
$p=$null
function Own {
 $p.Refresh();if($p.HasExited){throw 'owned counter exited'}
 $h=$p.MainWindowHandle;[uint32]$owner=0
 $null=[OwnWin]::GetWindowThreadProcessId($h,[ref]$owner)
 if($h-eq 0 -or $owner-ne $p.Id){throw 'owned HWND missing'}
 return $h
}
function Root { [System.Windows.Automation.AutomationElement]::FromHandle((Own)) }
function Node([string]$label){
 $r=Root;$cond=[System.Windows.Automation.PropertyCondition]::new([System.Windows.Automation.AutomationElement]::NameProperty,$label)
 $w=$r.FindFirst([System.Windows.Automation.TreeScope]::Descendants,$cond)
 if($w -and $w.Current.ProcessId -eq $p.Id){return $w}
}
function ReadCount {
 $r=Root;$cond=[System.Windows.Automation.PropertyCondition]::new([System.Windows.Automation.AutomationElement]::ControlTypeProperty,[System.Windows.Automation.ControlType]::Text)
 foreach($w in $r.FindAll([System.Windows.Automation.TreeScope]::Descendants,$cond)){
   try{if($w.Current.ProcessId-eq $p.Id -and $w.Current.Name -match '^Count: ([0-9]+)$'){return [int]$Matches[1]}}catch{}
 }
 return $null
}
function WaitCount([int]$n,[int]$ms=2500){
 $until=[DateTime]::UtcNow.AddMilliseconds($ms)
 do{try{if((ReadCount)-eq $n){return $true}}catch{};Start-Sleep -Milliseconds 50}while([DateTime]::UtcNow-lt $until)
 return $false
}
function CaptureButton {
 $w=Node 'Add one';if(!$w){throw 'Add one unavailable'}
 $pat=$null;if(!$w.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern,[ref]$pat)){throw 'own button not invokable'}
 return $pat
}
function FreshInvoke([int]$before){
 for($i=0;$i-lt 5;$i++){
  if((ReadCount)-eq ($before+1)){return}
  try{$fresh=CaptureButton;$fresh.Invoke()}catch{}
  if(WaitCount ($before+1) 800){return}
  $n=ReadCount
  if($null-ne $n -and $n-ne $before){throw "unexpected count $n"}
 }
 throw 'fresh UIA invoke did not route'
}
function CheckStale($old,[int]$before,[string]$name){
 try{$old.Invoke()}catch{}
 Start-Sleep -Milliseconds 700
 if(!(WaitCount $before)){throw "stale $name changed state"}
 $proof.witness[$name]=$true
}
function Resize([int]$width,[int]$height){
 $h=Own;$r=New-Object OwnWin+RECT;$w=New-Object OwnWin+RECT
 $null=[OwnWin]::GetClientRect($h,[ref]$r);$null=[OwnWin]::GetWindowRect($h,[ref]$w)
 if(![OwnWin]::SetWindowPos($h,[IntPtr]0,0,0,$width+$w.R-$w.L-$r.R,$height+$w.B-$w.T-$r.B,0x16)){throw 'resize rejected'}
 Start-Sleep -Milliseconds 700
 $h=Own;$null=[OwnWin]::GetClientRect($h,[ref]$r)
 if($r.R-ne $width -or $r.B-ne $height){throw 'own size mismatch'}
}
function NativeClick([int]$before){
 $h=Own;$null=[OwnWin]::SetForegroundWindow($h)
 for($i=0;$i-lt 4;$i++){
  if((ReadCount)-eq ($before+1)){return}
  $w=Node 'Add one';if(!$w){Start-Sleep -Milliseconds 250;continue}
  try{$rect=$w.Current.BoundingRectangle}catch{continue}
  if($rect.Width-le 0 -or $rect.Height-le 0){continue}
  $pt=New-Object OwnWin+POINT;$pt.X=[int]($rect.X+$rect.Width/2);$pt.Y=[int]($rect.Y+$rect.Height/2)
  $null=[OwnWin]::ScreenToClient($h,[ref]$pt)
  if($pt.X-lt 0 -or $pt.Y-lt 0){throw 'pointer coordinate outside owned client'}
  $lp=[IntPtr]([int]($pt.X-bor ($pt.Y-shl 16)))
  Start-Sleep -Milliseconds 25
  $null=[OwnWin]::PostMessage($h,0x201,[IntPtr]1,$lp)
  $null=[OwnWin]::PostMessage($h,0x202,[IntPtr]0,$lp)
  if(WaitCount ($before+1) 800){return}
  if((ReadCount)-ne $before){throw 'unexpected own native click result'}
 }
 throw 'owned native client click did not route'
}
try{
 $stdout=Join-Path $Stage 'stdout.txt';$stderr=Join-Path $Stage 'stderr.txt'
 $p=Start-Process $exe -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
 $null=$p.Handle
 @{pid=$p.Id;start=$p.StartTime.ToUniversalTime().ToString('o');path=$exe}|ConvertTo-Json -Compress|Set-Content (Join-Path $Stage 'child.json')
 $until=[DateTime]::UtcNow.AddSeconds(18)
 do{Start-Sleep -Milliseconds 150;$p.Refresh();if($p.HasExited){throw 'owned startup failed'}}while($p.MainWindowHandle-eq 0 -and [DateTime]::UtcNow-lt $until)
 $h=Own;if(![OwnWin]::IsWindowVisible($h)){throw 'owned counter hidden'}
 if(!(WaitCount 0 8000)){throw 'receipt-gated initial UIA tree unavailable'}
 $proof.witness.initial_confirmed_uia=$true
 FreshInvoke 0;$proof.witness.fresh_uia_click=$true
 $old=CaptureButton
 Resize 620 420
 CheckStale $old 1 'stale_resize_rejected'
 FreshInvoke 1;$proof.witness.post_resize_fresh=$true
 $old=CaptureButton
 $h=Own;$null=[OwnWin]::ShowWindowAsync($h,6);Start-Sleep -Milliseconds 800
 if(![OwnWin]::IsIconic($h)){throw 'minimize failed'}
 $null=[OwnWin]::ShowWindowAsync($h,9);Start-Sleep -Milliseconds 900
 if([OwnWin]::IsIconic($h)){throw 'restore failed'}
 CheckStale $old 2 'stale_hide_rejected'
 FreshInvoke 2;$proof.witness.post_restore_fresh=$true
 NativeClick 3;$proof.witness.native_pointer_click=$true
 $null=$p.CloseMainWindow();if(!$p.WaitForExit(5000)){throw 'clean close timeout'}
 $proof.exit=$p.ExitCode;if($proof.exit-ne 0){throw 'counter exit nonzero'}
 $trace=[IO.File]::ReadAllText($stdout)
 if($trace-notmatch 'WIN_RUNNER_REAL_RECEIPT_PROMOTED'){throw 'no exact native receipt-gated generation witness'}
 $proof.witness.native_receipt_promoted=$true
 $proof.sha_after=(Get-FileHash $exe).Hash.ToLower()
 if($proof.sha-ne $proof.sha_after){throw 'artifact changed'}
 $proof.status='COMPLETE'
}catch{$proof.error=$_.Exception.Message}
finally{
 if($p -and !$p.HasExited){$p.Kill();$p.WaitForExit()}
 $proof|ConvertTo-Json -Depth 6 -Compress|Set-Content -Encoding UTF8 (Join-Path $Stage 'proof.json')
}
if($proof.status-eq 'COMPLETE'){exit 0};exit 2
