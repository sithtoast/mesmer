# Tries Blood Remote's mouse driver on this PC. Run it as administrator:
#   powershell -ExecutionPolicy Bypass -File .\mouse-test.ps1 install   try it; undoes everything if it doesn't work
#   powershell -ExecutionPolicy Bypass -File .\mouse-test.ps1 mouse     have the mouse for 10 minutes, or until Ctrl+C
#   powershell -ExecutionPolicy Bypass -File .\mouse-test.ps1 remove    take the driver and its certificate off again
param([Parameter(Mandatory)][ValidateSet('install','mouse','remove')][string]$Do, [ValidateRange(1,600)][int]$Minutes=10)
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
$here=$PSScriptRoot; $k=Join-Path $here 'package'; $subject='CN=Blood Remote mouse driver'

function Certs { foreach($s in 'Root','TrustedPublisher','CA','My'){ Get-ChildItem "Cert:\LocalMachine\$s" | ? { $_.Subject -eq $subject -and $_.Issuer -eq $subject } } }
function Key($c) { [Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($c).Key }
function Quit($why) { $why; exit 1 }
function Drivers { Get-WindowsDriver -Online | ? { $_.ProviderName -eq 'Blood Remote' -and $_.OriginalFileName -like '*\bloodmouse.inf' } }
function Devices([switch]$Now) { Get-PnpDevice -PresentOnly:$Now -EA 0 | ? { $_.InstanceId -like 'SWD\BLOODREMOTE\*' -or $_.InstanceId -like 'HID\BLOODREMOTE\*' } }
function Count { $l=& cmd.exe /c "`"$here\server.exe`" devices 1 2>&1" | Select-String 'mice that count for Unreal games: (\d+)' | select -First 1; if($l){ [int]$l.Matches[0].Groups[1].Value } else { 'unknown' } }

# Takes off everything this script put on, and says whether anything is left
function Undo {
    $ErrorActionPreference='Continue'
    Get-Process hold -EA 0 | ? { $_.Path -eq "$here\hold.exe" } | Stop-Process -Force
    for($i=0; $i -lt 30 -and @(Devices -Now).Count; $i++){ Start-Sleep -Milliseconds 100 }
    Devices | sort { $_.InstanceId -like 'SWD*' } | % { $null=& pnputil.exe /remove-device $_.InstanceId }
    Drivers | % { $null=& pnputil.exe /delete-driver $_.Driver /uninstall }
    Certs | % { if($_.HasPrivateKey){ (Key $_).Delete() }; Remove-Item $_.PSPath }
    if(Test-Path $k){ Remove-Item -Recurse -Force $k }
    $c=@(Certs).Count; $d=@(Drivers).Count; $v=@(Devices).Count
    if($c+$d+$v){ "NOT everything is gone. Left: $c certificates, $d drivers, $v devices. Restart the PC and run 'remove' again." } else { "All gone: no certificate, driver or device of ours is left." }
}

if($PSVersionTable.PSEdition -ne 'Desktop'){ Quit "Start it with 'powershell', not 'pwsh'." }
if(-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){ Quit 'Run this in a terminal opened as administrator.' }

if($Do -eq 'remove'){ Undo; exit }

if($Do -eq 'mouse'){
    if(-not @(Drivers).Count){ Quit "The driver isn't installed. Run 'install' first." }
    "The mouse stays for $Minutes minutes. Press Ctrl+C to end it sooner."
    & "$here\hold.exe" ($Minutes*60); exit
}

$build=[Environment]::OSVersion.Version.Build; $arch=if($env:PROCESSOR_ARCHITECTURE -eq 'ARM64'){'arm64'}else{'amd64'}
"Windows build $build, $arch"
if($build -lt 22000){ Quit 'The driver needs Windows 11.' }
if(@(Certs).Count+@(Drivers).Count+(Test-Path $k)){ Quit "Something from an earlier try is still here. Run 'remove' first." }
if(-not (Test-Path "$env:SystemRoot\System32\vcruntime140.dll")){ Quit "Microsoft's Visual C++ runtime is missing, and the driver needs it." }
$ok=$false
try {
    $null=New-Item -ItemType Directory $k
    Copy-Item "$here\mouse-$arch.dll" "$k\BloodMouse.dll"
    (Get-Content "$here\BloodMouse.inf" -Raw).Replace('NTARCH',"NT$arch").Replace("`r",'').Replace("`n","`r`n") | Set-Content -Encoding ascii -NoNewline "$k\BloodMouse.inf"

    # A certificate only for this driver. Its secret key can't be copied out, and is deleted before Windows trusts it.
    $c=New-SelfSignedCertificate -Type CodeSigningCert -Subject $subject -CertStoreLocation Cert:\LocalMachine\My -KeyExportPolicy NonExportable -HashAlgorithm SHA256 -NotAfter (Get-Date).AddYears(10) -TextExtension @('2.5.29.19={critical}{text}CA=false')
    $key=Key $c; $name=$key.KeyName; $where=$key.Provider
    $null=Set-AuthenticodeSignature "$k\BloodMouse.dll" $c -HashAlgorithm SHA256
    $null=New-FileCatalog -Path $k -CatalogFilePath "$k\BloodMouse.cat" -CatalogVersion 2.0
    $null=Set-AuthenticodeSignature "$k\BloodMouse.cat" $c -HashAlgorithm SHA256
    $public=New-Object Security.Cryptography.X509Certificates.X509Certificate2 (,$c.RawData)
    $key.Delete(); Certs | % { Remove-Item $_.PSPath }
    if([Security.Cryptography.CngKey]::Exists($name,$where,[Security.Cryptography.CngKeyOpenOptions]::MachineKey)){ throw "The certificate's secret key could not be deleted, so I stopped before trusting it." }
    'Signed. The secret key is deleted.'

    foreach($s in 'Root','TrustedPublisher'){ $st=New-Object Security.Cryptography.X509Certificates.X509Store $s,'LocalMachine'; $st.Open('ReadWrite'); $st.Add($public); $st.Close() }
    foreach($f in 'BloodMouse.dll','BloodMouse.cat'){ $r=(Get-AuthenticodeSignature "$k\$f").Status; if($r -ne 'Valid'){ throw "The signature of $f is $r." } }
    "Trusted for now: $($public.Thumbprint)"

    $out=& pnputil.exe /add-driver "$k\BloodMouse.inf"; $code=$LASTEXITCODE
    if(-not @(Drivers).Count){ $out | ? { $_ } | % { "  $_" }; throw "Windows refused the driver (code 0x$('{0:x8}' -f $code))." }
    'Windows accepted the driver.'

    $before=Count
    $p=Start-Process "$here\hold.exe" -ArgumentList 25 -NoNewWindow -PassThru -RedirectStandardError "$k\hold.txt"
    for($i=0; $i -lt 40; $i++){ $m=@(Devices -Now | ? { $_.Class -eq 'Mouse' -and $_.Status -eq 'OK' }); if($m.Count){ break }; Start-Sleep -Milliseconds 250 }
    if(-not $m.Count){
        Devices -Now | % { "  $($_.Status), problem $($_.Problem): $($_.InstanceId)" }; Get-Content "$k\hold.txt" | % { "  $_" }
        throw 'The driver is there, but the mouse did not appear.'
    }
    $during=Count; Stop-Process $p -Force; $null=$p.WaitForExit(5000)
    for($i=0; $i -lt 50 -and @(Devices -Now).Count; $i++){ Start-Sleep -Milliseconds 100 }
    "The mouse appeared. Mice that count for Unreal games: $before before, $during with ours."
    if(@(Devices -Now).Count){ 'It has NOT gone away yet.' } else { 'It went away again when its program ended.' }
    $ok=$true
    "RESULT: it works on this PC. The driver stays installed until you run 'remove'."
} catch { "RESULT: it did not work. $($_.Exception.Message)" } finally { if(-not $ok){ 'Undoing it...'; Undo } }
