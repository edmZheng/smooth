param([switch]$CheckOnly)
$ErrorActionPreference='Stop'
if(![Environment]::Is64BitOperatingSystem){throw 'Requires 64-bit Windows'}
$src=$PSScriptRoot
$stage=Join-Path $env:TEMP ("SmoothSetup-"+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
$local=$env:LOCALAPPDATA
$desk=[Environment]::GetFolderPath('DesktopDirectory')
$menu=[Environment]::GetFolderPath('Programs')
if($CheckOnly){
 $local=$stage
 $desk=Join-Path $stage 'Desktop'
 $menu=Join-Path $stage 'Menu'
}elseif(Get-Process smooth -ErrorAction SilentlyContinue){throw '请先退出正在运行的 Smooth。'}
$app=Join-Path $local 'Programs\SmoothCustom'
$hdr=Join-Path $local 'Smooth\HDR'
$upd=Join-Path $local 'Smooth\HDRUpdater'
$marker=Join-Path $app 'custom-installed.txt'
$on=Join-Path $desk '一键切换HDR（开）.exe'
$off=Join-Path $desk '一键切换HDR（关）.exe'
$exe=Join-Path $app 'smooth.exe'
if(!(Test-Path -LiteralPath $marker)){
 foreach($item in @($on,$off,$exe,"$hdr\一键切换HDR.exe","$upd\Update.ps1")){
  if(Test-Path -LiteralPath $item){throw "检测到已有安装，已停止以避免覆盖 $item"}
 }
}
if((Test-Path -LiteralPath $on) -and (Test-Path -LiteralPath $off)){throw '桌面存在两个 HDR 开关，请先检查。'}
Push-Location -LiteralPath $src
try{
 foreach($line in Get-Content -LiteralPath "$src\SHA256SUMS"){
  $hash,$file=$line -split '  ',2
  if(!$file -or (Get-FileHash -LiteralPath "$src\$file").Hash -ne $hash){throw "文件校验失败 $file"}
 }
 $csc="$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
 function Build-Hdr([string]$name,[string]$icon,[string[]]$sources){
  & $csc /nologo /target:winexe /codepage:65001 /optimize+ "/win32icon:$icon" /resource:HDR.ico,color /resource:gray.ico,gray "/out:$stage\$name.exe" @sources
  if($LASTEXITCODE){throw "编译失败 $name"}
 }
 Build-Hdr desktop gray.ico @('dynamic.cs','suffix.cs')
 Build-Hdr launcher HDR.ico @('HdrLaunch.cs')
 $probe=Start-Process "$stage\desktop.exe" -ArgumentList '/probe' -WindowStyle Hidden -PassThru -Wait
 $target=$off
 if($probe.ExitCode -eq 10){
  Build-Hdr desktop HDR.ico @('dynamic.cs','suffix.cs')
  $target=$on
 }elseif($probe.ExitCode -ne 0){Write-Warning '无法读取 HDR 状态，初始使用灰色图标。'}
 $test=Start-Process "$src\smooth.exe" -ArgumentList '--hdr-version' -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput "$stage\version"
 if($test.ExitCode -or (Get-Content "$stage\version" -Raw).Trim() -ne 'Smooth-HDR/1 0.6.0'){throw 'Smooth 版本校验失败'}
 if((Test-Path -LiteralPath $exe) -and (Get-Item -LiteralPath $exe).VersionInfo.ProductVersion -ne '0.6.0'){throw '已有其他版本，停止覆盖。'}
 foreach($dir in @($app,$hdr,$upd,$desk,$menu)){[void][IO.Directory]::CreateDirectory($dir)}
 Copy-Item -LiteralPath "$src\smooth.exe" -Destination $exe -Force
 Copy-Item -LiteralPath "$stage\launcher.exe" -Destination "$hdr\一键切换HDR.exe" -Force
 if(!(Test-Path -LiteralPath $on) -and !(Test-Path -LiteralPath $off)){Copy-Item -LiteralPath "$stage\desktop.exe" -Destination $target}
 foreach($file in 'Update.ps1','Deploy.ps1','Install-HDR.ps1','Smooth-HDR.patch'){
  Copy-Item -LiteralPath "$src\$file" -Destination $upd -Force
 }
 $ws=New-Object -ComObject WScript.Shell
 foreach($name in 'Smooth 定制版','Smooth 定制版（试用）'){
  $link=$ws.CreateShortcut("$menu\$name.lnk")
  $link.TargetPath=$exe
  $link.WorkingDirectory=$app
  $link.Arguments=''
  if($name.EndsWith('（试用）')){$link.Arguments='--try'}
  $link.Save()
 }
 Set-Content -LiteralPath $marker -Value '0.6.0'
 if($CheckOnly){Write-Output "Check passed in $stage"}else{Write-Output '安装完成。请从开始菜单启动 Smooth 定制版，建议先选择试用。'}
}finally{Pop-Location}
