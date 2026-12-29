param(
 [Parameter(Mandatory)][ValidatePattern('^[A-Fa-f0-9]{32}$')][string]$Token,
 [Parameter(Mandatory)][ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$Before,
 [Parameter(Mandatory)][ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$After
)
# This user process only copies verified files. It does not run downloaded code.
$ErrorActionPreference='Stop'
$dir=Join-Path $env:LOCALAPPDATA 'Programs\SmoothCustom'
$live=Join-Path $dir 'smooth.exe'
$incoming=Join-Path $dir "smooth.$Token.tmp"
$previous=Join-Path $dir "smooth-backup-$Before.exe"
$source=Join-Path $PSScriptRoot 'candidate.exe'
function Get-Signal([string]$key){[Threading.EventWaitHandle]::OpenExisting("Local\SmoothHDR-$Token-$key")}
function Assert-FileHash([string]$path,[string]$hash){
 if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $hash){throw 'File changed'}
}
$swapped=$false
$ownsStage=$false
try {
 $ready=Get-Signal 'Ready'
 $proceed=Get-Signal 'Proceed'
 $changed=Get-Signal 'Changed'
 $accept=Get-Signal 'Accept'
 $undo=Get-Signal 'Undo'
 Assert-FileHash $live $Before
 if(Test-Path -LiteralPath $previous){Assert-FileHash $previous $Before}
 [IO.File]::Copy($source,$incoming,$false)
 $ownsStage=$true
 Assert-FileHash $incoming $After
 [void]$ready.Set()
 if(!$proceed.WaitOne(60000) -or $undo.WaitOne(0)){exit 21}
 Assert-FileHash $live $Before
 Assert-FileHash $incoming $After
 if(Test-Path -LiteralPath $previous){
  Assert-FileHash $previous $Before
  [IO.File]::Replace($incoming,$live,[System.Management.Automation.Language.NullString]::Value)
 }else{[IO.File]::Replace($incoming,$live,$previous)}
 $swapped=$true
 Assert-FileHash $live $After
 [void]$changed.Set()
 $answer=[Threading.WaitHandle]::WaitAny([Threading.WaitHandle[]]@($accept,$undo),90000)
 if($answer -eq 0){$swapped=$false;exit 0}
}catch{
 if(!$swapped){exit 22}
}finally{
 if($ownsStage -and (Test-Path -LiteralPath $incoming)){[IO.File]::Delete($incoming)}
 if($swapped){
  Assert-FileHash $previous $Before
  Assert-FileHash $live $After
  [IO.File]::Copy($previous,$incoming,$false)
  [IO.File]::Replace($incoming,$live,[System.Management.Automation.Language.NullString]::Value)
  Assert-FileHash $live $Before
 }
}
exit 23
