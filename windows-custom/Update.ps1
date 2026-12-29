param(
 [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
 [Parameter(Mandatory)][ValidatePattern('^[0-9a-fA-F]{64}$')][string]$Digest,
 [int]$Owner=0,[switch]$Trial,[switch]$CheckOnly
)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$log=Join-Path $root 'update.log'
$exe=Join-Path $env:LOCALAPPDATA 'Programs\SmoothCustom\smooth.exe'
$git='git.exe'
$curl="$env:windir\System32\curl.exe"
$stage=Join-Path $root 'candidate.exe'
$code=10
function Write-Step([int]$percent,[string]$note) {
 try{[Console]::WriteLine("HDR:$percent")}catch{}
 Add-Content -LiteralPath $log -Encoding UTF8 -Value "$(Get-Date -Format s) $note"
}
function Invoke-BuildCommand([string]$file,[string[]]$argv) {
 $ErrorActionPreference='Continue'
 & $file @argv 2>&1 | ForEach-Object {if("$_" -and "$_" -ne 'System.Management.Automation.RemoteException'){Add-Content -LiteralPath $log -Encoding UTF8 -Value "$_"}}
 if($LASTEXITCODE -ne 0){throw "$file failed with code $LASTEXITCODE"}
}
function Read-Program([string]$file,[string]$arg) {
 $si=New-Object Diagnostics.ProcessStartInfo
 $si.FileName=$file;$si.Arguments=$arg;$si.UseShellExecute=$false
 $si.RedirectStandardOutput=$true;$si.CreateNoWindow=$true
 $p=[Diagnostics.Process]::Start($si)
 if(!$p.WaitForExit(30000)){throw 'Validation timed out'}
 if($p.ExitCode -ne 0){throw "Validation failed: $arg ($($p.ExitCode))"}
 return $p.StandardOutput.ReadToEnd().Trim()
}
$lock=[Threading.Mutex]::new($false,'Local\Smooth-HDR-Update-1')
try{$acquired=$lock.WaitOne(0)}catch [Threading.AbandonedMutexException]{$acquired=$true}
if(!$acquired){exit 15}
try {
 Set-Location -LiteralPath $root
 $git=(Get-Command git.exe -CommandType Application -ErrorAction Stop).Source
 $installed=(Get-Item -LiteralPath $exe).VersionInfo.ProductVersion
 $oldHash=(Get-FileHash -LiteralPath $exe).Hash
 Write-Step 3 "Installed $installed, requested $Version. Check=$CheckOnly"
 if(!$CheckOnly){
  if($Owner -le 0 -or (Get-Process -Id $Owner).Path -ne $exe){throw 'Original instance missing'}
  if([version]$Version -le [version]$installed){throw 'Not an upgrade'}
 }
 if(!(Test-Path "$root\..\HDR\一键切换HDR.exe")){throw 'Missing HDR launcher'}
 $json=Join-Path $root 'latest.json'
 Invoke-BuildCommand $curl @('-fsSL','--proto','=https','--proto-redir','=https','--retry','2','--max-time','60','https://api.github.com/repos/fursonek/smooth/releases/latest','-o',$json)
 $rel=Get-Content $json -Raw -Encoding UTF8|ConvertFrom-Json
 $asset=$rel.assets|Where-Object name -eq 'smooth.exe'
 $tag=$rel.tag_name
 if($rel.draft -or $rel.prerelease -or $tag -cnotin @("v$Version",$Version) -or $asset.digest -ne "sha256:$Digest" -or $asset.browser_download_url -ne "https://github.com/fursonek/smooth/releases/download/$tag/smooth.exe"){throw 'Official stable release metadata mismatch'}
 $repo='https://github.com/fursonek/smooth.git'
 $env:GIT_TERMINAL_PROMPT='0'
 $env:GIT_HTTP_LOW_SPEED_LIMIT='100'
 $env:GIT_HTTP_LOW_SPEED_TIME='90'
 $src=Join-Path $root ('src-'+$Version+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
 Write-Step 10 "Fetching official tag $tag"
 Invoke-BuildCommand $git @('-c','advice.detachedHead=false','clone','-q','--no-recurse-submodules','-c','core.autocrlf=false','--depth','1','--single-branch','--branch',$tag,$repo,$src)
 if((& $git -C $src remote get-url origin) -cne $repo){throw 'Unexpected upstream'}
 Set-Location -LiteralPath $src
 $commit=& $git rev-parse HEAD
 $tagCommit=& $git rev-parse --verify "refs/tags/$tag^{commit}"
 if(!$commit -or $commit -cne $tagCommit){throw 'Not the expected release tag'}
 $code=12
 Write-Step 21 "Commit $commit. Checking HDR patch."
 $patch=Join-Path $root 'Smooth-HDR.patch'
 Invoke-BuildCommand $git @('apply','--check',$patch)
 Invoke-BuildCommand $git @('apply',$patch)
 Invoke-BuildCommand $git @('diff','--check')
 if(!(Select-String -SimpleMatch 'st.hdr, Act::Hdr' -Path crates\shell\src\views\quick.rs) -or !(Select-String -SimpleMatch 'let done = run_hdr_update(' -Path crates\shell\src\update.rs)){throw 'Required hooks missing'}
 $code=13
 Write-Step 32 'Building from Cargo.lock'
 $pathBefore=$env:Path
 $env:CARGO_TARGET_DIR=Join-Path $root 'target'
 $cargo=(Get-Command cargo.exe -CommandType Application -ErrorAction Stop).Source
 Invoke-BuildCommand $cargo @('build','--locked','--profile','fast','-p','smooth-shell','--bin','smooth')
 $env:Path=$pathBefore
 Remove-Item Env:CARGO_HOME,Env:CARGO_TARGET_DIR,Env:WINDRES,Env:AR,Env:CARGO_HTTP_TIMEOUT,Env:CARGO_NET_RETRY,Env:GIT_TERMINAL_PROMPT,Env:GIT_HTTP_LOW_SPEED_LIMIT,Env:GIT_HTTP_LOW_SPEED_TIME -ErrorAction SilentlyContinue
 Set-Location -LiteralPath $root
 Write-Step 81 'Verifying resource, version, HDR update entry and quick settings'
 Copy-Item "$root\target\fast\smooth.exe" $stage -Force
 if((Get-Item $stage).VersionInfo.ProductVersion -ne $Version){throw 'Resource version mismatch'}
 if((Read-Program $stage '--version') -ne "Smooth $Version" -or (Read-Program $stage '--hdr-version') -ne "Smooth-HDR/1 $Version"){throw 'Wrong binary'}
 $png=Join-Path $src 'quick.png'
 $null=Read-Program $stage ('--render quick "'+$png+'" zh-cn scale=1.4')
 if((Get-Item $png).Length -lt 5000){throw 'Panel render failed'}
 $hash=(Get-FileHash $stage).Hash
 Write-Step 90 "Verified candidate SHA256=$hash, preview $png"
 if($CheckOnly){Write-Step 100 'Dry run passed';exit 0}
 . "$root\Deploy.ps1"
 exit 0
}catch{
 Write-Step 0 ("FAILED "+$_.Exception.Message+" "+$_.ScriptStackTrace)
 exit $code
}finally{$lock.ReleaseMutex();$lock.Dispose()}
