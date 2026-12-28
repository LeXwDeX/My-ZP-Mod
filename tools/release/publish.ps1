# On the maintenance PC. -Stage: fetch dist/MyZombieTweaks-<version>.zip, check it, put the ZIP into the shared candidate folder.
# -Promote (only after live.sh said RELEASE_OK): put it live in the shared folder. Only files that differ from the last
# package are copied (-Old: its extracted folder); -Check compares every file and may run beside the client's installer.
param([Parameter(Mandatory)][string]$Version,[Parameter(Mandatory)][string]$Sha,[Parameter(Mandatory)][string]$Work,[string]$Old,
    [string]$Server,[switch]$Stage,[switch]$Promote,[switch]$Check)
$ErrorActionPreference='Stop'
$r=(Get-Item 'Z:\*\模组发布').FullName; $zip="MyZombieTweaks-$Version.zip"; $x="$Work\x"; $new="$x\mods\MyZombieTweaks"; $live="$r\MyZombieTweaks_lua"
function Get-Hashes([string]$Dir){ $h=@{}; Get-ChildItem -LiteralPath $Dir -Recurse -File | ForEach-Object -ThrottleLimit 32 -Parallel { [pscustomobject]@{ k=$_.FullName.Substring(($using:Dir).Length+1); h=(Get-FileHash -LiteralPath $_.FullName).Hash } } | ForEach-Object { $h[$_.k]=$_.h }; $h }
if($Stage){
    New-Item -ItemType Directory -Force $x | Out-Null
    scp -q "${Server}:/DATA/Coding/My-ZP-Mod/dist/$zip" "$Work\$zip"
    if((Get-FileHash "$Work\$zip").Hash -ne $Sha){ throw 'zip hash' }
    $j=Start-ThreadJob { param($a,$b) Copy-Item $a $b -Force; (Get-FileHash $b).Hash } -ArgumentList "$Work\$zip","$r\发布候选\$zip"
    Expand-Archive "$Work\$zip" $x -Force
    if((Receive-Job $j -Wait) -ne $Sha){ throw 'shared zip hash' }
    "STAGED $zip"
}
if($Promote){
    if((Get-FileHash "$r\发布候选\$zip").Hash -ne $Sha){ throw 'shared zip hash' }
    $n=Get-Hashes $new; $o=if($Old){ Get-Hashes "$Old\mods\MyZombieTweaks" }else{ Get-Hashes $live }
    $copy=@($n.Keys | Where-Object { $o[$_] -ne $n[$_] }); $gone=@($o.Keys | Where-Object { -not $n.ContainsKey($_) })
    foreach($k in $copy){ $d="$live\$k"; New-Item -ItemType Directory -Force (Split-Path $d) | Out-Null; Copy-Item -LiteralPath "$new\$k" $d -Force; if((Get-FileHash -LiteralPath $d).Hash -ne $n[$k]){ throw "copy $k" } }
    foreach($k in $gone){ if(Test-Path -LiteralPath "$live\$k"){ Remove-Item -LiteralPath "$live\$k" -Force } }
    Copy-Item "$x\MyZombieTweaks_jar\MyZombieTweaks.jar" "$r\MyZombieTweaks_jar\MyZombieTweaks.jar" -Force
    Move-Item "$r\发布候选\$zip" "$r\发布包\$zip"
    Get-ChildItem "$r\发布包" -Filter 'MyZombieTweaks-*.zip' | Where-Object Name -ne $zip | Remove-Item -Force
    "PROMOTED $Version copied $($copy.Count) removed $($gone.Count)"
}
if($Check){
    $n=Get-Hashes $new; $l=Get-Hashes $live
    $bad=@($n.Keys | Where-Object { $l[$_] -ne $n[$_] })+@($l.Keys | Where-Object { -not $n.ContainsKey($_) })
    if($bad){ throw "shared folder differs: $($bad.Count) $($bad | Select-Object -First 5)" }
    if((Get-FileHash "$r\MyZombieTweaks_jar\MyZombieTweaks.jar").Hash -ne (Get-FileHash "$x\MyZombieTweaks_jar\MyZombieTweaks.jar").Hash){ throw 'jar' }
    "SHARED_OK $($n.Count)"
}
