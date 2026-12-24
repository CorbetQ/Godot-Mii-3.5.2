using System;
using System.IO;
using System.Runtime.InteropServices;

using System.Threading;
using System.Windows;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace MiiPlaza;

internal static class Program
{
    [STAThread]
    static int Main(string[] args)
    {
        bool test = args.Length == 2 && args[0] == "--self-test";
        try {
            var app = new Application();
            if (test) {
                Directory.CreateDirectory(args[1]);
                Test(Path.GetFullPath(args[1]));
                return 0;
            }
            using var guard = new Mutex(true, @"Local\MiiPlaza.Windows", out bool first);
            if (!first) { MessageBox.Show("Mii Plaza est déjà ouvert."); return 0; }
            using var engine = new Engine();
            return app.Run(new MainWindow(engine));
        } catch (Exception ex) {
            if (test) File.WriteAllText(Path.Combine(args[1], "failure.txt"),ex.ToString());
            else MessageBox.Show(ex.Message, "Mii Plaza", MessageBoxButton.OK, MessageBoxImage.Error);
            return 1;
        }
    }

    static void Save(string path,BitmapSource src)
    {
        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(src));
        using var output=File.Create(path);
        encoder.Save(output);
    }

    // Exercise the packaged DLL, resources, shader compilation, readback and
    // persistence on an ARM64 host, with a disposable library and no network.
    static void Test(string dir)
    {
        if (RuntimeInformation.ProcessArchitecture != Architecture.Arm64)
            throw new InvalidOperationException("Architecture inattendue.");
        var root=Directory.CreateTempSubdirectory("plaza-");
        try {
            using (var engine=new Engine(root.FullName)) {
                File.WriteAllText(Path.Combine(dir,"renderer.txt"),engine.Renderer);
                var page=engine.Step("pref.style","rtx");
                var scene=page["scene"]!.AsObject();
                if (scene["style"]!.ToString()!="rtx") throw new InvalidOperationException("RTX");
                scene["view"]="head";
                var pixels = new byte[640*640*4];
                var image = engine.Render(scene,640,640,0);
                image.CopyPixels(pixels,640*4,0);
                int contrast=0;
                for(int i=4;i<pixels.Length;i+=4) if (Math.Abs(pixels[i]-pixels[0])>30) contrast++;
                if(contrast<5000) throw new InvalidOperationException("Rendu vide");
                Save(Path.Combine(dir,"RTX.png"),image);
                if(engine.Glb(scene["avatar"]!.AsObject()) is not [103,108,84,70,..])
                    throw new InvalidOperationException("Export GLB");
                engine.Thumbnail(scene,120,120);
                if(engine.Step("go","library")["route"]!.ToString()!="library")
                    throw new InvalidOperationException("Bibliothèque");
                if(MainWindow.EncodeQr("MP1:exemple").Length < 100)
                    throw new InvalidOperationException("QR");
                var place=engine.Step("go","life")["scene"]!.AsObject();
                if (place["crowd"] == null || place["style"]!.ToString() != "rtx")
                    throw new InvalidOperationException("Place RTX");
                place["light"]="night";
                place["crowd"]!["weather"]=2;
                BitmapSource town;
                int tries=0;
                do {
                    if(++tries>32) throw new InvalidOperationException("Atlas de la place");
                    town=engine.Render(place,768,480,0.25);
                } while(engine.Pending);
                Save(Path.Combine(dir,"Place.png"),town);
                engine.Step("go","home");
            }
            using var second=new Engine(root.FullName);
            if(second.Step("")["settings"]!["style"]!.ToString()!="rtx")
                throw new InvalidOperationException("Sauvegarde");
            second.Step("pref.music","false");
            var window=new MainWindow(second);
            window.Show();
            window.Dispatcher.Invoke(()=>{},DispatcherPriority.ApplicationIdle);
            window.UpdateLayout();
            var view=new RenderTargetBitmap((int)window.ActualWidth,(int)window.ActualHeight,96,96,System.Windows.Media.PixelFormats.Pbgra32);
            view.Render(window);
            Save(Path.Combine(dir,"Windows.png"),view);
            window.Send("go","new");
            window.Send("template","4");
            window.Dispatcher.Invoke(()=>{},DispatcherPriority.ApplicationIdle);
            window.UpdateLayout();
            var atelier=new RenderTargetBitmap(view.PixelWidth,view.PixelHeight,96,96,System.Windows.Media.PixelFormats.Pbgra32);
            atelier.Render(window);
            Save(Path.Combine(dir,"Atelier.png"),atelier);
            window.Send("discard");
            window.Close();
            File.WriteAllText(Path.Combine(dir,"success.txt"),"ARM64 / RTX / GLB / WPF / sauvegarde / Place / QR / Atelier");
        } finally { root.Delete(true); }
    }
}
