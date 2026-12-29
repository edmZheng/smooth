# Called from Update.ps1 only after all checks pass. Start and test Smooth as the user.
$ErrorActionPreference='Stop'
$code=14
$token=[guid]::NewGuid().ToString('N')
$signals=@{}
function Write-InstallLog([string]$line){
 Add-Content -LiteralPath $log -Encoding UTF8 -Value "$(Get-Date -Format s) $line"
}
function Wait-InstallSignal([string]$name){
 for($i=0;$i -lt 150;$i++){
  if($signals[$name].WaitOne(200)){return}
  if($helper.HasExited){throw "Installer stopped ($($helper.ExitCode)) before $name"}
 }
 throw "Installer timed out at $name"
}
function Get-LiveSmooth {
 Get-Process -Name smooth -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $exe}
}
function Stop-SmoothForUpdate {
 $cmd=Start-Process -FilePath $exe -ArgumentList '--quit' -WindowStyle Hidden -PassThru
 if(!$cmd.WaitForExit(15000)){throw 'Quit timed out'}
 for($i=0;$i -lt 70;$i++){
  if(!(Get-LiveSmooth)){return}
  Start-Sleep -Milliseconds 200
 }
 throw 'Smooth is still running'
}
function Start-UserSmooth {
 $options=@{FilePath=$exe;WorkingDirectory=(Split-Path $exe);WindowStyle='Hidden';PassThru=$true}
 if($Trial){$options.ArgumentList='--try'}
 Start-Process @options
}
if((Get-Process -Id $Owner).Path -ne $exe -or (Get-FileHash $exe).Hash -ne $oldHash){throw 'Running version changed'}
$stopping=$false
$accepted=$false
try {
 foreach($key in 'Ready','Proceed','Changed','Accept','Undo'){
  $signals[$key]=[Threading.EventWaitHandle]::new($false,[Threading.EventResetMode]::ManualReset,"Local\SmoothHDR-$token-$key")
 }
 Write-Step 96 'Preparing per-user install'
 $admin=Join-Path $root 'Install-HDR.ps1'
 $params="-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""$admin"" -Token $token -Before $oldHash -After $hash"
 $helper=Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -WindowStyle Hidden -ArgumentList $params -PassThru
 Wait-InstallSignal Ready
 $code=16
 if((Get-Process -Id $Owner).Path -ne $exe){throw 'Smooth session changed'}
 $stopping=$true
 Stop-SmoothForUpdate
 $cfg=Join-Path (Split-Path $root) 'config.toml'
 $saved=Join-Path $root "config-$token.toml"
 if(Test-Path $cfg){[IO.File]::Copy($cfg,$saved,$false)}
 [void]$signals.Proceed.Set()
 Wait-InstallSignal Changed
 if((Get-FileHash $exe).Hash -ne $hash){throw 'Installed file mismatch'}
 $new=Start-UserSmooth
 $stable=0
 for($i=0;$i -lt 60;$i++){
  Start-Sleep -Milliseconds 500
  $new.Refresh()
  if($new.HasExited){throw 'Updated Smooth quit prematurely'}
  if($new.MainWindowHandle -ne 0 -and $new.Responding){$stable++}else{$stable=0}
  if($stable -ge 20){break}
 }
 if($stable -lt 20){throw 'Updated Smooth did not become responsive'}
 [void]$signals.Accept.Set()
 if(!$helper.WaitForExit(10000) -or $helper.ExitCode -ne 0){throw 'Installer did not commit'}
 $accepted=$true
 Write-InstallLog "Updated to $Version. Backup smooth-backup-$oldHash.exe"
}finally{
 if(!$accepted -and $stopping){
  if($signals.Changed.WaitOne(0) -and (Get-LiveSmooth)){
   try{Stop-SmoothForUpdate}catch{Write-InstallLog $_.Exception.Message}
  }
  [void]$signals.Undo.Set()
  if(!$signals.Proceed.WaitOne(0)){[void]$signals.Proceed.Set()}
  if($helper){[void]$helper.WaitForExit(35000)}
  if((Get-FileHash $exe).Hash -eq $oldHash){
   if($saved -and (Test-Path $saved)){[IO.File]::Copy($saved,$cfg,$true)}
   if(!(Get-LiveSmooth)){$null=Start-UserSmooth}
   Write-InstallLog 'Previous version restored'
  }else{Write-InstallLog 'Rollback requires attention'}
 }
 foreach($s in $signals.Values){$s.Dispose()}
}
