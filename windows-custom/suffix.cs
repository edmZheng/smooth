using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Reflection;
class Colors {
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr BeginUpdateResource(string file,bool delete);
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool UpdateResource(IntPtr h,IntPtr type,IntPtr name,ushort lang,byte[] data,int size);
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool EndUpdateResource(IntPtr h,bool discard);
 static void Set(IntPtr h,int type,int id,byte[] bytes){
 if(!UpdateResource(h,(IntPtr)type,(IntPtr)id,0,bytes,bytes.Length))throw new System.ComponentModel.Win32Exception();
 }
 public static void Prepare(bool on){
 var a=Assembly.GetExecutingAssembly();
 string p=a.Location;
 string tmp=Path.Combine(Path.GetDirectoryName(p),Guid.NewGuid().ToString("N")+".tmp");
 File.Copy(p,tmp);
 try{
 using(var stream=a.GetManifestResourceStream(on?"color":"gray"))
 using(var reader=new BinaryReader(stream)){
 IntPtr h=BeginUpdateResource(tmp,false);
 if(h==IntPtr.Zero)throw new System.ComponentModel.Win32Exception();
 try{
 var group=new MemoryStream();
 var writer=new BinaryWriter(group);
 writer.Write(reader.ReadBytes(4));int n=reader.ReadUInt16();writer.Write((ushort)n);
 for(int i=1;i<=n;i++){
 stream.Position=6+16*(i-1);
 writer.Write(reader.ReadBytes(8));int len=reader.ReadInt32();
 writer.Write(len);writer.Write((ushort)(i+1));
 stream.Position=reader.ReadInt32();
 Set(h,3,i+1,reader.ReadBytes(len));
 }
 Set(h,14,32512,group.ToArray());
 }catch{EndUpdateResource(h,true);throw;}
 if(!EndUpdateResource(h,false))throw new System.ComponentModel.Win32Exception();
 }
 var psi=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe"));
 psi.UseShellExecute=false;psi.CreateNoWindow=true;
 psi.EnvironmentVariables["HdrSource"]=tmp;psi.EnvironmentVariables["HdrTarget"]=p;
 psi.EnvironmentVariables["HdrParent"]=Process.GetCurrentProcess().Id.ToString();
 psi.EnvironmentVariables["HdrStamp"]=File.GetLastWriteTimeUtc(p).Ticks.ToString();
 string stem=Path.GetFileNameWithoutExtension(p);
 if(stem.EndsWith("（开）") || stem.EndsWith("（关）"))stem=stem.Substring(0,stem.Length-3);
 string dest=Path.Combine(Path.GetDirectoryName(p),stem+(on?"（开）":"（关）")+Path.GetExtension(p));
 if(dest!=p && File.Exists(dest))throw new IOException();
 psi.EnvironmentVariables["HdrDest"]=dest;
 psi.Arguments=@"-NoProfile -NonInteractive -Command ""$ErrorActionPreference='Stop';$t=$env:HdrSource;$p=$env:HdrTarget;$d=$env:HdrDest;try{Wait-Process -Id $env:HdrParent -Timeout 15 -ErrorAction SilentlyContinue;for($i=0;$i -lt 15;$i++){if([IO.File]::GetLastWriteTimeUtc($p).Ticks -ne [long]$env:HdrStamp){return};try{[IO.File]::Replace($t,$p,[System.Management.Automation.Language.NullString]::Value);break}catch{Start-Sleep -Milliseconds 100}};if($p -ne $d -and ![IO.File]::Exists($t)){[IO.File]::Move($p,$d)}}finally{[IO.File]::Delete($t)}""";
 Process.Start(psi).Dispose();
 }catch{File.Delete(tmp);throw;}
 }
}
