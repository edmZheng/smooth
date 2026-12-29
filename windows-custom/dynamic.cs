using System.Windows.Forms;
using System.Drawing;
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Threading;

public static class DesktopHDR {
    [DllImport("user32.dll")]
    static extern int GetDisplayConfigBufferSizes(int flags,out uint paths,out uint modes);
    [DllImport("user32.dll")]
    static extern int QueryDisplayConfig(int flags,ref uint paths,[Out] int[] p,ref uint modes,[Out] int[] m,IntPtr topology);
    [DllImport("user32.dll")]
    static extern int DisplayConfigGetDeviceInfo([In,Out] int[] info);
    [DllImport("user32.dll")]
    static extern int DisplayConfigSetDeviceInfo([In] int[] info);
    static void Check(int error) {
        if(error!=0) throw new Win32Exception(error);
    }
    static int[] Read(int[] p,int i) {
        int[] q={15,36,p[i+5],p[i+6],p[i+7],0,0,0,0};
        Check(DisplayConfigGetDeviceInfo(q));
        return q;
    }
    public static void Run(string option) {
        using(var guard=new Mutex(false,@"Local\EDMDesktopHDR")) {
            if(!guard.WaitOne(0)) return;
            try { Toggle(option); } finally {guard.ReleaseMutex();}
        }
    }
    static void Toggle(string option) {
        uint n,m;
        Check(GetDisplayConfigBufferSizes(2,out n,out m));
        // Each active path occupies 72 bytes, each mode 64 bytes.
        int[] p=new int[n*18];
        Check(QueryDisplayConfig(2,ref n,p,ref m,new int[m*16],IntPtr.Zero));
        bool found=false; int on=0,off=0;
        for(int i=0;i<n*18;i+=18) {
            var q=Read(p,i);
            if(option=="/status") {
                active |= (q[5]&16)!=0 && q[8]==2;
                Console.WriteLine("Target {0} flags={1:X} mode={2} HDR preference={3}",q[4],q[5],q[8],(q[5]&32)!=0);
                continue;
            }
            if((q[5]&16)==0) continue;
            found=true;
            bool enable=(q[5]&32)==0; if(enable) on++; else off++;
            Check(DisplayConfigSetDeviceInfo(new int[]{16,24,q[2],q[3],q[4],enable?1:0}));
            for(int t=0;t<20;t++) {
                Thread.Sleep(150);
                q=Read(p,i);
                if(((q[5]&32)!=0)==enable && (q[8]==2)==enable) break;
            }
            if(((q[5]&32)!=0)!=enable || (q[8]==2)!=enable)
                throw new Exception("HDR 未按预期切换，请检查 Windows 显示设置和电源限制。");
        }
        if(found) result=on==0?"HDR 已关闭":off==0?"HDR 已开启":"HDR 已开启 "+on+" 台，已关闭 "+off+" 台"; if(!found && option!="/status") throw new Exception("当前没有检测到支持 HDR 的活动显示器。");
    }
    static bool active;
    static string result;
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [STAThread]
    public static int Main(string[] args) {
        if(args.Length==1 && args[0]=="/probe"){
            try { Run("/status"); return active ? 10 : 0; } catch { return 2; }
        }
        SetProcessDPIAware();
        try {
            Run("");
            if(result!=null) {
                try{Colors.Prepare(result!="HDR 已关闭");}catch{result+="（图标更新失败）";} Thread.Sleep(400);
                System.Windows.Forms.Application.Run(new Notice(result));
            }
            return 0;
        } catch(Exception e) {
            System.Windows.Forms.MessageBox.Show(e.Message,"HDR 切换失败");
            return 1;
        }
    }}
sealed class Notice : Form {
    readonly System.Windows.Forms.Timer clock=new System.Windows.Forms.Timer();
    protected override bool ShowWithoutActivation {get{return true;}}
    protected override CreateParams CreateParams {
        get {var p=base.CreateParams;p.ExStyle|=0x08000080;return p;}
    }
    public Notice(string message) {
        Text=message;
        FormBorderStyle=FormBorderStyle.None;
        ShowInTaskbar=false;
        TopMost=true;
        StartPosition=FormStartPosition.Manual;
        AutoScaleMode=AutoScaleMode.None;
        BackColor=Color.FromArgb(31,34,40);
        ForeColor=Color.White;
        Font=new Font("Microsoft YaHei UI",12,FontStyle.Bold);
        var size=TextRenderer.MeasureText(message,Font);
        int h=size.Height*2;
        var area=Screen.PrimaryScreen.WorkingArea;
        ClientSize=new Size(size.Width+h,h);
        Location=new Point(area.Left+(area.Width-Width)/2,area.Bottom-Height*2);
        var label=new Label{Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleCenter,Text=message};
        Controls.Add(label);
        clock.Interval=2000;
        clock.Tick+=delegate{clock.Stop();Close();};
        Shown+=delegate{clock.Start();};
        FormClosed+=delegate{clock.Dispose();};
    }
}
