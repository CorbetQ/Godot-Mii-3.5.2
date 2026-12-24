using System;
using System.Diagnostics;
using System.IO;
using System.Text.Json.Nodes;
using System.Windows.Media;

namespace MiiPlaza;

// The Rust session names a destination, never a path. Only an explicit local
// picker may provide a personal song. Its reference stays outside plaza.json.
internal sealed class Music : IDisposable
{
    static readonly string Assets = Path.Combine(AppContext.BaseDirectory, "assets");
    static readonly string Selection = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "MiiPlaza", "music-path.txt");

    MediaPlayer? song, cue;
    JsonObject? lastPage;
    string personal = "", key = "", home = "home";
    double gain, phase;
    bool opened, disposed;

    internal Music()
    {
        try
        {
            if (File.Exists(Selection) && new FileInfo(Selection).Length <= 131072)
            {
                string path = File.ReadAllText(Selection);
                if (LocalAudio(path)) personal = path;
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException)
        {
            Debug.WriteLine(e.Message);
        }
    }

    static bool LocalAudio(string path) =>
        Path.IsPathFullyQualified(path) && !path.StartsWith(@"\\", StringComparison.Ordinal)
        && Uri.TryCreate(path, UriKind.Absolute, out var uri) && uri.IsFile && !uri.IsUnc
        && Path.GetExtension(path).ToLowerInvariant() is ".mp3" or ".wav" or ".m4a" or ".wma"
        && File.Exists(path);

    internal void Choice(string path)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(Selection)!);
        if (path.Length == 0) File.Delete(Selection);
        else
        {
            if (!LocalAudio(path)) throw new IOException("Sélectionne un fichier audio local accessible.");
            File.WriteAllText(Selection, path);
        }
        if (personal != path && key == "personal") Stop();
        personal = path;
    }

    static double Level(JsonObject prefs, string name) =>
        prefs.Flag(name, true) ? Math.Clamp(prefs.Number(name + "_level", 80), 0, 100) / 100.0 : 0;

    internal void Show(JsonObject page)
    {
        if (disposed || page["settings"] is not JsonObject prefs) return;
        bool film = page["film_audio"] is JsonObject;
        double effects = film ? 0 : Level(prefs, "sounds");
        if (effects == 0) { cue?.Close(); cue = null; }
        else if (!ReferenceEquals(lastPage, page))
        {
            string name = page.Text("cue");
            if (name is "adjust" or "back" or "cancel" or "channel" or "failure" or "guide" or "qr" or "success")
            {
                cue ??= new MediaPlayer();
                cue.Volume = effects;
                cue.Open(new Uri(Path.Combine(Assets, "art", "hand", name + ".wav")));
                cue.Play();
            }
        }
        lastPage = page;
        gain = Level(prefs, "music");
        if (film || gain == 0) { Stop(); return; }

        var preview = page["music_preview"] as JsonObject;
        var view = preview ?? page;
        int share = view.Number("share_music");
        int layer = view.Number("editor_layer");
        home = view.Flag("home_reduced") ? "reduced" : "home";
        string next =
            share is >= 1 and <= 3 && (preview != null || prefs.Flag("share_music", true)) ? $"share{share}" :
            layer is >= 1 and <= 9 && (preview != null || prefs.Flag("editor_music", true)) ? $"editor{layer}" :
            preview == null && personal.Length > 0 ? "personal" : home;
        Switch(next);
    }

    // The exported versions of a score share the same musical landmarks.
    // Keep a fractional position even across the 60 s / 80 s share switch.
    static (string Family, double Seconds) Loop(string id) => id switch
    {
        "home" or "reduced" => ("home", 100),
        "share1" or "share2" => ("share", 60),
        "share3" => ("share", 80),
        _ when id.StartsWith("editor", StringComparison.Ordinal) => ("editor", 4_189_091.0 / 48_000),
        _ => ("", 0)
    };

    double Volume => key == "personal" ? gain * 0.32 : gain;

    void Switch(string next)
    {
        if (next == key && song != null)
        {
            if (opened) song.Volume = Volume;
            return;
        }

        var from = Loop(key);
        var to = Loop(next);
        if (to.Seconds == 0 || from.Family != to.Family) phase = 0;
        else if (song != null && opened) phase = song.Position.TotalSeconds % from.Seconds / from.Seconds;
        Stop();
        key = next;
        string path = next == "personal" ? personal : Path.Combine(Assets, "audio", next + ".mp3");
        var player = new MediaPlayer { Volume = 0 };
        song = player;
        player.MediaOpened += (_, _) =>
        {
            if (song != player) return;
            if (phase > 0) player.Position = TimeSpan.FromSeconds(phase * to.Seconds);
            player.Volume = Volume;
            opened = true;
        };
        player.MediaEnded += (_, _) =>
        {
            if (song != player) return;
            player.Position = TimeSpan.Zero;
            player.Play();
        };
        player.MediaFailed += (_, e) =>
        {
            if (song != player) return;
            Debug.WriteLine(e.ErrorException.Message);
            Stop();
            if (next == "personal") personal = "";
            if (next != home) Switch(home);
        };
        player.Open(new Uri(path));
        player.Play();
    }

    void Stop()
    {
        var old = song;
        song = null;
        key = "";
        opened = false;
        old?.Close();
    }

    public void Dispose()
    {
        disposed = true;
        Stop();
        cue?.Close();
        cue = null;
        lastPage = null;
    }
}
