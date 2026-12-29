using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;
using System.Reflection;
[assembly:AssemblyTitle("HDR")]
[assembly:AssemblyDescription("一键切换 HDR")]
class HdrLaunch {
 public static string Locate(){
 var desktop=Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
 string a=Path.Combine(desktop,"一键切换HDR（开）.exe"), b=Path.Combine(desktop,"一键切换HDR（关）.exe");
 if(File.Exists(a)==File.Exists(b)) throw new IOException("请确认桌面上仅有一个「一键切换HDR（开）」或「一键切换HDR（关）」程序。");
 return File.Exists(a)?a:b;
 }
 public static void Toggle(){
 var path=Locate();
 Process.Start(new ProcessStartInfo(path){UseShellExecute=false,WorkingDirectory=Path.GetDirectoryName(path)}).Dispose();
 }
 [STAThread] public static void Main(){
 try{Toggle();} catch(Exception e){MessageBox.Show(e.Message,"HDR");}
 }
}
