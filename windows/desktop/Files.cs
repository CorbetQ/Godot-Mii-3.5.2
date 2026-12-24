using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text.Json.Nodes;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Microsoft.Win32;

namespace MiiPlaza;

internal partial class MainWindow
{
    private bool capturing;

    private bool Native(string action, string arg)
    {
        if (action == "go" && arg == "share.update")
        {
            Process.Start(new ProcessStartInfo("https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/latest")
                { UseShellExecute = true });
            return true;
        }
        if (!action.StartsWith("native.", StringComparison.Ordinal)) return false;
        switch (action)
        {
            case "native.exit": Close(); break;
            case "native.bench": _ = Benchmark(Field.Read(arg)); break;
            case "native.cache.clear":
                portraits.Clear();
                Notify("Cache des portraits vidé");
                break;
            case "native.music":
                if (Open("Choisir une musique", "Musique|*.mp3;*.wav;*.m4a;*.wma") is string file)
                {
                    music.Choice(file);
                    music.Show(page);
                }
                break;
            case "native.musicReset":
                music.Choice("");
                music.Show(page);
                break;
            case "native.photo": _ = Photo(); break;
            case "native.handbook":
            case "native.share.guide": PrintDocument(Field.Read(arg)); break;
            case "native.film.clear": break;
            case "native.film": _ = ExportFilm(Field.Read(arg)); break;
            case "native.glb": Save("Mii.glb", engine.Glb(Field.Read(arg))); break;
            case "native.piece": ImportPiece(); break;
            case "native.share.backup":
                Save("Mii-Plaza.json", File.ReadAllBytes(Path.Combine(engine.DataDirectory, "plaza.json")));
                break;
            case "native.share.file":
                var request = Field.Read(arg);
                Save(Path.GetFileName(request.Text("name")), Convert.FromBase64String(request.Text("data")));
                break;
            case "native.share.pick": Pick(arg); break;
            case "native.share.qr": MakeQr(Field.Read(arg)); break;
            case "native.share.stop":
            case "native.share.pass.stop": break;
            default: Notify("Cette opération nécessite la version Android."); break;
        }
        return true;
    }

    private string? Open(string title, string filter)
    {
        var open = new OpenFileDialog {
            Title = title, Filter = filter, CheckFileExists = true, Multiselect = false
        };
        return open.ShowDialog(this) == true ? open.FileName : null;
    }

    private static byte[] ReadBounded(string path, int maximum)
    {
        using var input = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read);
        if (input.Length < 1 || input.Length > maximum)
            throw new InvalidDataException($"Le fichier doit contenir entre 1 et {maximum:N0} octets.");
        var bytes = new byte[(int)input.Length];
        input.ReadExactly(bytes);
        return bytes;
    }

    private string? ExportPath(string name)
    {
        string ext = Path.GetExtension(name);
        var save = new SaveFileDialog {
            FileName = name, Title = "Exporter", DefaultExt = ext, OverwritePrompt = true,
            Filter = ext == "" ? "Tous les fichiers|*.*" : $"Fichier {ext}|*{ext}"
        };
        if (save.ShowDialog(this) != true) return null;
        var privateRoot = Path.TrimEndingDirectorySeparator(engine.DataDirectory) + Path.DirectorySeparatorChar;
        if (Path.GetFullPath(save.FileName).StartsWith(privateRoot, StringComparison.OrdinalIgnoreCase))
            throw new IOException("Choisis un dossier hors des données internes de Mii Plaza.");
        return save.FileName;
    }

    private void Save(string name, byte[] bytes)
    {
        if (bytes.Length == 0) throw new InvalidDataException("Aucune donnée à exporter.");
        if (ExportPath(name) is not string path) return;
        string temp = Path.Combine(Path.GetDirectoryName(path)!, Path.GetRandomFileName());
        try
        {
            File.WriteAllBytes(temp, bytes);
            File.Move(temp, path, true);
            Notify($"Fichier enregistré • {Path.GetFileName(path)}");
        }
        finally { File.Delete(temp); }
    }

    private void ImportPiece()
    {
        if (Open("Importer un accessoire", "Accessoire GLB|*.glb") is not string path) return;
        var bytes = ReadBounded(path, 5_000_000);
        if (!engine.ValidatePiece(bytes)) throw new InvalidDataException("Ce modèle GLB n’est pas compatible.");
        string key = Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant();
        var directory = Directory.CreateDirectory(Path.Combine(engine.DataDirectory, "pieces"));
        string target = Path.Combine(directory.FullName, key + ".glb");
        if (!File.Exists(target))
        {
            if (directory.EnumerateFiles().Sum(f => f.Length) + bytes.Length > 32L * 1024 * 1024)
                throw new IOException("Les accessoires utilisent déjà les 32 Mio disponibles.");
            string temporary = Path.Combine(directory.FullName, Path.GetRandomFileName());
            try
            {
                File.WriteAllBytes(temporary, bytes);
                File.Move(temporary, target);
            }
            finally { File.Delete(temporary); }
        }
        Send("piece", key);
    }

    private void Pick(string kind)
    {
        bool picture = kind is "extra_screen" or "extra_fabric" or "image";
        var (filter, maximum) = kind switch
        {
            "backup" => ("Sauvegarde Mii Plaza|*.json", 64 * 1024 * 1024),
            "inspect_json" => ("Fichiers JSON|*.json;*.miiplaza", 1024 * 1024),
            "extra_pack" => ("Collection|*.json;*.miipack;*.miiplaza|Tous les fichiers|*.*", 5_000_000),
            "avatar" => ("Fichier Mii|*.miiplaza;*.json;*.mii;*.bin|Tous les fichiers|*.*", 24 * 1024),
            _ when picture => ("Image|*.png;*.jpg;*.jpeg;*.bmp", 20_000_000),
            _ => throw new NotSupportedException("Import disponible sur Android.")
        };
        if (Open("Importer", filter) is not string path) return;
        byte[] bytes = ReadBounded(path, maximum);
        if (kind == "backup")
        {
            // Fixed staging path. Rust checks the available RAM, validates the
            // database, and asks the user before replacing their library.
            string incoming = Path.Combine(engine.DataDirectory, "plaza-incoming.json");
            try
            {
                File.WriteAllBytes(incoming, bytes);
                Send("share.event.backup_ready");
            }
            finally { File.Delete(incoming); }
            return;
        }
        if (picture)
        {
            var bitmap = Decode(bytes, kind == "image" ? 2048 : 1024);
            if (kind == "image") { ReadQr(bitmap); return; }
            bytes = kind == "extra_screen" ? Png(bitmap) : Fabric(bitmap);
        }
        Send("share.event." + kind, Convert.ToBase64String(bytes));
    }

    private async Task Benchmark(JsonObject avatar)
    {
        int token = generation;
        var spec = new JsonObject { ["avatar"] = avatar, ["view"] = "body", ["style"] = preferences.Text("style", "satin") };
        var times = new double[3];
        Notify("Test du rendu en cours…");
        try
        {
            for (int q = 0; q <= 2; q++)
            {
                spec["quality"] = q;
                var samples = new double[3];
                for (int i = 0; i <= 3; i++)
                {
                    await Dispatcher.Yield(DispatcherPriority.Background);
                    if (generation != token || closed) return;
                    spec["yaw"] = i * 14 - 21;
                    var watch = Stopwatch.StartNew();
                    engine.Thumbnail(spec, 640, 640);
                    if (i > 0) samples[i - 1] = watch.Elapsed.TotalMilliseconds;
                }
                Array.Sort(samples);
                times[q] = samples[1];
            }
            string mode = times[2] <= 20 ? "Élevé" : times[1] <= 32 ? "Normal" : "Éco";
            Send("diag.result", $"Profil conseillé • {mode}\nÉco {times[0]:F1} ms   Normal {times[1]:F1} ms   Élevé {times[2]:F1} ms");
            Notify("Mesure terminée");
        }
        catch (Exception ex) { Notify("Mesure indisponible. " + ex.Message); }
    }

    private async Task Photo()
    {
        if (scene == null || capturing) return;
        int token = generation;
        capturing = true;
        try
        {
            if (scene.Flag("timer"))
            {
                Notify("Photo dans 3 secondes…");
                await Task.Delay(3000);
                if (closed || token != generation) return;
            }
            var cfg = scene.DeepClone().AsObject();
            cfg["transparent"] = cfg.Flag("alpha_export");
            int side = preferences.Number("photo_size") == 2160 ? 2160 : 1080;
            BitmapSource shot = engine.Render(cfg, side, side, clock.Elapsed.TotalSeconds);
            Schedule();
            Save($"Mii-Plaza-{DateTime.Now:yyyyMMdd-HHmmss}.png", Png(Captioned(cfg, shot)));
        }
        catch (Exception ex) { Notify("Photo indisponible. " + ex.Message); }
        finally { capturing = false; }
    }

    private static BitmapSource Captioned(JsonObject cfg, BitmapSource shot)
    {
        int side = shot.PixelWidth;
        string text = CaptionOf(cfg);
        if (!string.IsNullOrEmpty(text))
        {
            var visual = new DrawingVisual();
            using (var ctx = visual.RenderOpen())
            {
                ctx.DrawImage(shot, new Rect(0, 0, side, side));
                var caption = new FormattedText(text, CultureInfo.CurrentCulture, FlowDirection.LeftToRight,
                    new Typeface("Segoe UI Semibold"), side * (cfg.Flag("caption_large") ? .055 : .04), Brushes.White, 1)
                    { MaxTextWidth = side * .82, TextAlignment = TextAlignment.Center };
                double top = cfg.Flag("caption_top") ? side * .05 : side * .95 - caption.Height;
                double pad = side * .02;
                ctx.DrawRoundedRectangle(new SolidColorBrush(Color.FromArgb(176, 24, 35, 49)), null,
                    new Rect((side - caption.Width) / 2 - pad, top - pad,
                        caption.Width + 2 * pad, caption.Height + 2 * pad), pad, pad);
                ctx.DrawText(caption, new Point((side - caption.MaxTextWidth) / 2, top));
            }
            var poster = new RenderTargetBitmap(side, side, 96, 96, PixelFormats.Pbgra32);
            poster.Render(visual);
            shot = poster;
        }
        return shot;
    }
}
