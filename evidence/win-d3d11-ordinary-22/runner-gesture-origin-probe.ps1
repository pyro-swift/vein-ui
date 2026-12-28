param([string]$Stage,[int]$Delay=30)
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
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll",SetLastError=true)] public static extern IntPtr SendMessageTimeout(IntPtr h,uint msg,UIntPtr w,IntPtr l,uint flags,uint timeout,out UIntPtr result);
}
'@
$p=$null
$script:pairs=@()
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

function ActualForeground {
 $h=Own
 if([OwnWin]::GetForegroundWindow()-ne $h){throw 'own foreground unavailable'}
}
function AcquireForeground {
 $h=Own
 if([OwnWin]::GetForegroundWindow()-ne $h){
   if(![OwnWin]::SetForegroundWindow($h)){throw 'own foreground denied'}
 }
 $until=[DateTime]::UtcNow.AddMilliseconds(800)
 do{if([OwnWin]::GetForegroundWindow()-eq $h){return};Start-Sleep -Milliseconds 50}until([DateTime]::UtcNow-ge $until)
 throw 'own foreground not confirmed'
}
function Generation {
 $h=Own
 $r=[UIntPtr]::Zero
 $ok=[OwnWin]::SendMessageTimeout($h,0x86E7,[UIntPtr]::Zero,[IntPtr]0,2,750,[ref]$r)
 if($ok-eq [IntPtr]::Zero){throw 'owned diagnostic generation query failed'}
 return $r.ToUInt64()
}
function StableGeneration {
 $limit=[DateTime]::UtcNow.AddSeconds(4)
 do {
  ActualForeground
  $g=Generation;Start-Sleep -Milliseconds 125
  $next=Generation
  if($g-gt 0 -and $g-eq $next){return $g}
 }until([DateTime]::UtcNow-ge $limit)
 throw 'owned positive stable generation unavailable'
}
function WaitLabel([string]$label,[int]$ms=2500){
 $until=[DateTime]::UtcNow.AddMilliseconds($ms)
 do{try{if(Node $label){return $true}}catch{};Start-Sleep -Milliseconds 50}while([DateTime]::UtcNow-lt $until)
 return $false
}

function PointerRows {
 $trace=[IO.File]::ReadAllText((Join-Path $Stage 'stderr.txt'))
 return @([regex]::Matches($trace,'VEIN_CAPTURE (4|5) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([01])'))
}
function ClickPair([string]$label,[uint64]$g,[string]$prefix){
 $h=Own
 $w=Node $label;if(!$w){throw "fresh owned action unavailable: $label"}
 $rect=$w.Current.BoundingRectangle
 if($rect.Width-le 0 -or $rect.Height-le 0){throw 'empty action rectangle'}
 $pt=New-Object OwnWin+POINT;$pt.X=[int]($rect.X+$rect.Width/2);$pt.Y=[int]($rect.Y+$rect.Height/2)
 if(![OwnWin]::ScreenToClient($h,[ref]$pt)){throw 'own point transform refused'}
 $client=New-Object OwnWin+RECT;if(![OwnWin]::GetClientRect($h,[ref]$client) -or $pt.X-lt 0 -or $pt.Y-lt 0 -or $pt.X-ge $client.R -or $pt.Y-ge $client.B){throw 'pointer outside owned client'}
 $lp=[IntPtr]([int]($pt.X-bor ($pt.Y-shl 16)))
 ActualForeground; $downGen=Generation
 $proof.witness[$prefix+'_fresh_before_down']=($downGen-eq $g -and $downGen-gt 0)
 if(!$proof.witness[$prefix+'_fresh_before_down']){throw 'generation changed before down'}
 if(![OwnWin]::PostMessage($h,0x201,[IntPtr]1,$lp)){throw 'own down enqueue refused'}
 Start-Sleep -Milliseconds $Delay
 ActualForeground; $upGen=Generation
 if(![OwnWin]::PostMessage($h,0x202,[IntPtr]0,$lp)){throw 'own up enqueue refused'}
 $proof.witness[$prefix+'_pre_up_transition']=($upGen-ne $downGen)
 $script:pairs+=@{prefix=$prefix;generation=$downGen}

}
try{
 $stdout=Join-Path $Stage 'stdout.txt';$stderr=Join-Path $Stage 'stderr.txt'
 $p=Start-Process $exe -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
 $null=$p.Handle
 @{pid=$p.Id;start=$p.StartTime.ToUniversalTime().ToString('o');path=$exe}|ConvertTo-Json -Compress|Set-Content (Join-Path $Stage 'child.json')
 $until=[DateTime]::UtcNow.AddSeconds(14)
 do{Start-Sleep -Milliseconds 150;$p.Refresh();if($p.HasExited){throw 'owned startup failed'}}while($p.MainWindowHandle-eq 0 -and [DateTime]::UtcNow-lt $until)
 $h=Own;if(![OwnWin]::IsWindowVisible($h)){throw 'owned counter hidden'}
 if(!(WaitCount 0 5000)){throw 'initial receipt-gated UIA unavailable'}
 if(!(WaitLabel 'Refresh: 0')){throw 'expected static counter'}
 AcquireForeground
 $g0=StableGeneration
 $proof.witness.foreground_confirmed=$true
 ClickPair 'Add one' $g0 'fresh'
 if(!(WaitCount 1 2500)){throw 'fresh static pointer did not route'}
 if(!(WaitLabel 'Refresh: 0')){throw 'periodic refresh unexpectedly occurred'}
 $proof.witness.one_fresh_static_click=$true
 $g1=StableGeneration
 if($g1-eq $g0){throw 'expected new authority after static click'}
 $proof.witness.post_click_generation_transition=$true
 # Separate explicit refresh and stale UIA provider from the initial native click.
 $old=CaptureButton
 ClickPair 'Refresh once' $g1 'refresh'
 if(!(WaitLabel 'Refresh: 1')){throw 'explicit native refresh did not route'}
 $g2=StableGeneration
 if($g2-eq $g1){throw 'explicit refresh did not change authority'}
 $proof.witness.refresh_transition=$true
 CheckStale $old 1 'stale_refresh_rejected'
 if((Generation)-ne $g2){throw 'static authority changed after stale action'}
 $proof.witness.static_generation_held=$true
 # Negative: actual raw FFI event only after a native Down was admitted
 # and the diagnostic confirms ordinary generation zero and a held permit.
 $w=Node 'Add one';if(!$w){throw 'raw negative target unavailable'}
 $rect=$w.Current.BoundingRectangle
 $pt=New-Object OwnWin+POINT;$pt.X=[int]($rect.X+$rect.Width/2);$pt.Y=[int]($rect.Y+$rect.Height/2)
 if(![OwnWin]::ScreenToClient($h,[ref]$pt)){throw 'raw negative coordinate transform refused'}
 $lp=[IntPtr]([int]($pt.X-bor ($pt.Y-shl 16)))
 ActualForeground
 $rawGen=Generation
 if($rawGen-ne $g2 -or ![OwnWin]::PostMessage($h,0x201,[IntPtr]1,$lp)){throw 'raw negative native down refused'}
 $rawPosted=$false
 $until=[DateTime]::UtcNow.AddMilliseconds(500)
 do {
    ActualForeground
    $r=[UIntPtr]::Zero
    if([OwnWin]::SendMessageTimeout($h,0x86E8,[UIntPtr]::Zero,$lp,2,750,[ref]$r)-eq [IntPtr]::Zero){throw 'raw fixture query failed'}
    if($r.ToUInt64()-eq 1){$rawPosted=$true;break}
    Start-Sleep -Milliseconds 2
 }until([DateTime]::UtcNow-ge $until)
 if(!$rawPosted){throw 'raw negative pending native paint not observed'}
 $proof.witness.raw_posted_exact_pending=$true
 Start-Sleep -Milliseconds 100
 if(![OwnWin]::PostMessage($h,0x202,[IntPtr]0,$lp)){throw 'own capture cleanup up refused'}
 Start-Sleep -Milliseconds 400
 if((ReadCount)-ne 1){throw 'raw event or cleanup release mutated counter'}
 $proof.witness.raw_and_cleanup_no_action=$true
 $null=$p.CloseMainWindow();if(!$p.WaitForExit(5000)){throw 'clean close timeout'}
 $proof.exit=$p.ExitCode;if($proof.exit-ne 0){throw 'counter exit nonzero'}
 if([IO.File]::ReadAllText($stdout)-notmatch 'WIN_RUNNER_REAL_RECEIPT_PROMOTED'){throw 'receipt promotion absent'}
 $proof.witness.native_receipt_promoted=$true
 $proof.sha_after=(Get-FileHash $exe).Hash.ToLower()
 if($proof.sha-ne $proof.sha_after){throw 'artifact changed'}
 $rows=@(PointerRows)
 if($rows.Count-ne ($script:pairs.Count*2+3)){throw 'wrong native enqueue witness count'}
 for($i=0;$i-lt $script:pairs.Count;$i++){
    $pair=$script:pairs[$i];$m=@($rows[$i*2],$rows[$i*2+1]);$g=[uint64]$pair.generation
    $ok=($m[0].Groups[1].Value-eq '4' -and $m[1].Groups[1].Value-eq '5' -and [uint64]$m[0].Groups[2].Value-eq $g -and [uint64]$m[1].Groups[2].Value-eq $g -and [uint64]$m[1].Groups[3].Value-gt [uint64]$m[0].Groups[3].Value)
    $proof.witness[$pair.prefix+'_actual_pair_same_generation']=$ok
    $proof.witness[$pair.prefix+'_held_release_native']=([uint64]$m[1].Groups[6].Value-eq $g)
    $proof.witness[$pair.prefix+'_release_during_pending']=([uint64]$m[1].Groups[4].Value-eq 0 -and [uint64]$m[1].Groups[5].Value-ne 0)
    $proof.witness[$pair.prefix+'_queued_origin']=($m[0].Groups[7].Value-eq '1' -and $m[1].Groups[7].Value-eq '1')
    if(!$ok -or !$proof.witness[$pair.prefix+'_held_release_native'] -or !$proof.witness[$pair.prefix+'_queued_origin']){throw 'native release did not carry exact one-shot capture'}
 }
 $base=$script:pairs.Count*2
 $down=$rows[$base];$raw=$rows[$base+1];$cleanup=$rows[$base+2]
 $proof.witness.raw_released_generation_zero=($down.Groups[1].Value-eq '4' -and $down.Groups[7].Value-eq '1' -and [uint64]$down.Groups[2].Value-eq $rawGen -and $raw.Groups[1].Value-eq '5' -and $raw.Groups[7].Value-eq '0' -and [uint64]$raw.Groups[2].Value-eq 0 -and [uint64]$raw.Groups[4].Value-eq 0 -and [uint64]$raw.Groups[5].Value-ne 0 -and [uint64]$raw.Groups[6].Value-eq $rawGen -and $cleanup.Groups[7].Value-eq '1' -and $cleanup.Groups[1].Value-eq '5')
 if(!$proof.witness.raw_released_generation_zero){throw 'raw FFI received captured authority or did not occur while held'}
 $proof.status='COMPLETE'
}catch{$proof.error=$_.Exception.Message}
finally{
 if($p -and !$p.HasExited){
   $null=$p.CloseMainWindow()
   if(!$p.WaitForExit(2500)){$p.Kill();$p.WaitForExit()}
 }
 # Collect observations after the writer exited even if the native click itself failed.
 if($script:pairs.Count-gt 0 -and (Test-Path (Join-Path $Stage 'stderr.txt'))){
   try {
     $rows=@(PointerRows)
     foreach($i in 0..($script:pairs.Count-1)){
       $pair=$script:pairs[$i]
       if($rows.Count-ge ($i*2+2)){
         $m=@($rows[$i*2],$rows[$i*2+1]);$g=[uint64]$pair.generation
         $proof.witness[$pair.prefix+'_actual_pair_same_generation']=($m[0].Groups[1].Value-eq '4' -and $m[1].Groups[1].Value-eq '5' -and [uint64]$m[0].Groups[2].Value-eq $g -and [uint64]$m[1].Groups[2].Value-eq $g -and [uint64]$m[1].Groups[3].Value-gt [uint64]$m[0].Groups[3].Value)
         $proof.witness[$pair.prefix+'_held_release_native']=([uint64]$m[1].Groups[6].Value-eq $g)
         $proof.witness[$pair.prefix+'_release_during_pending']=([uint64]$m[1].Groups[4].Value-eq 0 -and [uint64]$m[1].Groups[5].Value-ne 0)
       }
     }
   }catch{}
 }
 $proof|ConvertTo-Json -Depth 6 -Compress|Set-Content -Encoding UTF8 (Join-Path $Stage 'proof.json')
}
if($proof.status-eq 'COMPLETE'){exit 0};exit 2
