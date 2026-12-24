using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace MiiPlaza;

// The window owns this instance. Rust, ANGLE and frame readback all run on the
// dispatcher thread. No system-installed OpenGL driver or .NET runtime needed.
internal sealed unsafe class Engine : IDisposable
{
    const string Angle = "av_libglesv2.dll", Plaza = "plaza.dll";
    const int End = 0x3038;
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate nint Proc(nint name);
    [DllImport(Angle)] static extern nint EGL_GetPlatformDisplayEXT(int platform, nint native, int[] attrs);
    [DllImport(Angle)] static extern uint EGL_Initialize(nint display, out int major, out int minor);
    [DllImport(Angle)] static extern uint EGL_ChooseConfig(nint d, int[] attrs, out nint config, int n, out int count);
    [DllImport(Angle)] static extern nint EGL_CreateContext(nint d, nint cfg, nint share, int[] attrs);
    [DllImport(Angle)] static extern nint EGL_CreatePbufferSurface(nint d, nint cfg, int[] attrs);
    [DllImport(Angle)] static extern uint EGL_MakeCurrent(nint d, nint draw, nint read, nint ctx);
    [DllImport(Angle)] static extern uint EGL_DestroySurface(nint d, nint surface);
    [DllImport(Angle)] static extern uint EGL_DestroyContext(nint d, nint ctx);
    [DllImport(Angle)] static extern uint EGL_Terminate(nint d);
    [DllImport(Angle)] static extern int EGL_GetError();
    [DllImport(Angle)] static extern nint EGL_GetProcAddress(nint name);
    [DllImport(Angle)] static extern void glReadPixels(int x, int y, int w, int h, int format, int type, byte* pixels);
    [DllImport(Angle)] static extern nint glGetString(int what);
    [DllImport(Angle)] static extern int glGetError();

    [DllImport(Plaza)] static extern nint plaza_open([MarshalAs(UnmanagedType.LPUTF8Str)] string data,
        [MarshalAs(UnmanagedType.LPUTF8Str)] string assets, Proc load);
    [DllImport(Plaza)] static extern nint plaza_step([MarshalAs(UnmanagedType.LPUTF8Str)] string action,
        [MarshalAs(UnmanagedType.LPUTF8Str)] string arg, long free, long ram, long frames);
    [DllImport(Plaza)] static extern nint plaza_frame([MarshalAs(UnmanagedType.LPUTF8Str)] string scene,
        int width, int height, float t, int thumb);
    [DllImport(Plaza)] static extern int plaza_hit(float x, float y);
    [DllImport(Plaza)] static extern nint plaza_glb([MarshalAs(UnmanagedType.LPUTF8Str)] string avatar);
    [DllImport(Plaza)] static extern int plaza_validate(byte[] data, nuint length);
    [DllImport(Plaza)] static extern void plaza_free(nint s);
    [DllImport(Plaza)] static extern void plaza_close();

    static readonly Proc Resolve = EGL_GetProcAddress;
    nint display, config, context, surface;
    int sw, sh;
    long frames;
    bool opened;
    byte[] scratch = Array.Empty<byte>();
    public string DataDirectory { get; }
    public string Renderer => Marshal.PtrToStringAnsi(glGetString(0x1F01)) ?? "";
    public bool Pending { get; private set; }

    static string Read(nint ptr)
    {
        try {
            string s = Marshal.PtrToStringUTF8(ptr) ?? throw new InvalidOperationException("Réponse vide du moteur.");
            if (s.StartsWith('!')) throw new InvalidOperationException(s[1..]);
            return s;
        } finally { plaza_free(ptr); }
    }

    public Engine(string? dataDirectory = null)
    {
        DataDirectory = dataDirectory ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "MiiPlaza");
        Directory.CreateDirectory(DataDirectory);
        string assets = Path.Combine(AppContext.BaseDirectory, "assets");
        if (!Directory.Exists(assets)) throw new DirectoryNotFoundException("Extrais l’archive complète avant de lancer Mii Plaza.");
        try {
            // D3D11 hardware first. WARP keeps remote sessions usable.
            if (!TryInit(false)) {
                ReleaseGL();
                if (!TryInit(true)) throw GraphicsError("Initialisation de Direct3D 11");
            }
            Read(plaza_open(DataDirectory, assets, Resolve));
            opened = true;
        } catch { Dispose(); throw; }
    }

    bool TryInit(bool software)
    {
        int[] attrs = software
            ? new[] {0x3203,0x3208,0x3209,0x320B, End}
            : new[] {0x3203,0x3208, End};
        display = EGL_GetPlatformDisplayEXT(0x3202, 0, attrs);
        if (display == 0 || EGL_Initialize(display, out _, out _) == 0) return false;
        int[] cfg = {0x3033,1, 0x3040,0x40, 0x3024,8, 0x3023,8, 0x3022,8, 0x3021,8, 0x3025,24, End};
        if (EGL_ChooseConfig(display,cfg,out config,1,out int count)==0 || count==0) return false;
        context = EGL_CreateContext(display,config,0,new[]{0x3098,3,End});
        return context != 0 && Surface(16,16);
    }

    static Exception GraphicsError(string where) => new InvalidOperationException($"{where} (EGL 0x{EGL_GetError():X}).");
    bool Surface(int w, int h)
    {
        if (surface != 0 && w <= sw && h <= sh) return true;
        int width = Math.Max(sw, w), height = Math.Max(sh, h);
        var next = EGL_CreatePbufferSurface(display,config,new[]{0x3057,width,0x3056,height,End});
        if (next == 0) return false;
        if (EGL_MakeCurrent(display,next,next,context)==0) {
            EGL_DestroySurface(display,next);
            return false;
        }
        if (surface != 0) EGL_DestroySurface(display,surface);
        surface=next; sw=width; sh=height;
        return true;
    }

    public JsonObject Step(string action,string arg="")
    {
        long free = 0;
        try { free = new DriveInfo(Path.GetPathRoot(DataDirectory)!).AvailableFreeSpace; } catch (IOException) {}
        return JsonNode.Parse(Read(plaza_step(action,arg,free,GC.GetGCMemoryInfo().TotalAvailableMemoryBytes,frames)))!.AsObject();
    }
    public byte[] Glb(JsonObject avatar) => Convert.FromBase64String(Read(plaza_glb(avatar.ToJsonString())));
    public bool ValidatePiece(byte[] data) => plaza_validate(data,(nuint)data.Length)!=0;
    public int Hit(float x,float y) => plaza_hit(x,y);
    public BitmapSource Thumbnail(JsonObject scene,int width,int height) => Draw(scene,width,height,0,true);
    public BitmapSource Render(JsonObject scene,int width,int height,double elapsed) => Draw(scene,width,height,elapsed,false);

    BitmapSource Draw(JsonObject scene,int w,int h,double t,bool thumb)
    {
        if (w<1 || h<1 || w>4096 || h>4096) throw new ArgumentOutOfRangeException(nameof(w));
        if (!Surface(w,h)) throw GraphicsError("Surface de rendu");
        var status = Read(plaza_frame(scene.ToJsonString(),w,h,(float)t,thumb?1:0));
        if (!thumb) { Pending=status=="pending"; frames++; }
        int stride=w*4;
        if (scratch.Length < stride*h) scratch = new byte[stride*h];
        fixed (byte* pixels = scratch) {
            glReadPixels(0,0,w,h,0x1908,0x1401,pixels);
            int err = glGetError();
            if (err != 0) throw new InvalidOperationException($"Lecture de l’image (GLES 0x{err:X}).");
            // RGBA bottom-up -> premultiplied BGRA, top-down. No second staging buffer.
            uint* p=(uint*)pixels;
            for (int y=0;y<(h+1)/2;y++)
                for(int x=0;x<w;x++){
                    int i=y*w+x, j=(h-1-y)*w+x;
                    uint a=p[i], b=p[j];
                    p[i]=Swap(b); p[j]=Swap(a);
                }
        }
        var image = BitmapSource.Create(w,h,96,96,PixelFormats.Pbgra32,null,scratch,stride);
        image.Freeze();
        return image;
    }
    static uint Swap(uint c) => (c&0xff00ff00u)|((c&255u)<<16)|((c>>16)&255u);
    void ReleaseGL()
    {
        if (display == 0) return;
        EGL_MakeCurrent(display,0,0,0);
        if (surface != 0) EGL_DestroySurface(display,surface);
        if (context != 0) EGL_DestroyContext(display,context);
        EGL_Terminate(display);
        surface=context=display=0;
        sw=sh=0;
    }
    public void Dispose()
    {
        if (opened) { plaza_close(); opened=false; }
        ReleaseGL();
    }
}
