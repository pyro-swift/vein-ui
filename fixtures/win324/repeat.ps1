$ErrorActionPreference = 'Stop'
Get-FileHash diag324/ir/blood0.exe,he324/ir/blood0.exe | ForEach-Object { "$($_.Path) $($_.Hash)" }
foreach ($mode in 0,1) {
    $env:BLOOD_UI_PREFER_WARP = "$mode"
    $env:BLOOD_UI_FORCE_WARP = "$mode"
    foreach ($i in 1..3) {
        foreach ($dir in 'diag324','he324','diag324') {
            $process = Start-Process -FilePath ".\$dir\ir\blood0.exe" -RedirectStandardError log.txt -Wait -PassThru -NoNewWindow
            "$mode $i $dir $($process.ExitCode)"
            Get-Content log.txt | Group-Object | ForEach-Object { "$($_.Count) $($_.Name)" }
        }
    }
}
