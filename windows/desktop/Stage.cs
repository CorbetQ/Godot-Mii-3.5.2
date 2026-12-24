using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace MiiPlaza;

internal partial class MainWindow
{
    private JsonObject? scene;
    private readonly Stopwatch clock = new();
    private readonly DispatcherTimer frame = new(DispatcherPriority.Background);
    private readonly Dictionary<string, BitmapSource> portraits = new();
    private string sceneRoute = "";
    private double angle, originalYaw, settle, dynamicScale = 1;
    private int fastFrames;

    [StructLayout(LayoutKind.Sequential)]
    private struct PowerStatus
    {
        public byte Connected, Flags, Percent, Saver;
        public uint SecondsLeft, SecondsTotal;
    }

    [DllImport("kernel32.dll")]
    private static extern bool GetSystemPowerStatus(out PowerStatus status);

    private bool Saving => preferences.Flag("power_saver", true)
        && GetSystemPowerStatus(out var power) && power.Saver == 1;

    private void SetupStage()
    {
        frame.Tick += (_, _) => RenderFrame();
        StateChanged += (_, _) =>
        {
            if (WindowState == WindowState.Minimized)
            {
                clock.Stop();
                frame.Stop();
                game.Stop();
            }
            else
            {
                clock.Start();
                Schedule();
                if (page.Number("delay_ms") > 0) game.Start();
            }
        };
        Stage.SizeChanged += (_, _) =>
        {
            Stage.Clip = new RectangleGeometry(new Rect(0, 0, Stage.ActualWidth, Stage.ActualHeight), 21, 21);
            Schedule();
        };
        Point start = default;
        double baseAngle = 0;
        Preview.MouseLeftButtonDown += (_, e) =>
        {
            if (scene == null) return;
            start = e.GetPosition(Preview);
            baseAngle = angle;
            Preview.CaptureMouse();
        };
        Preview.MouseMove += (_, e) =>
        {
            if (!Preview.IsMouseCaptured || scene == null || scene["crowd"] != null) return;
            angle = (baseAngle + (e.GetPosition(Preview).X - start.X) * 210 / Math.Max(1, Preview.ActualWidth)) % 360;
            scene["yaw"] = originalYaw + angle;
            if (!frame.IsEnabled) Schedule();
        };
        Preview.MouseLeftButtonUp += (_, e) =>
        {
            if (!Preview.IsMouseCaptured) return;
            Preview.ReleaseMouseCapture();
            if (scene?["crowd"] == null) return;
            Point end = e.GetPosition(Preview);
            double w = Math.Max(1, Preview.ActualWidth), h = Math.Max(1, Preview.ActualHeight);
            if ((end - start).Length > 6)
                Send("create.life.pan", FormattableString.Invariant($"{(start.X - end.X) / w},{(start.Y - end.Y) / h}"));
            else
            {
                int id = engine.Hit((float)(end.X / w), (float)(end.Y / h));
                if (id >= 0) Send("create.life.focus", id.ToString(CultureInfo.InvariantCulture));
            }
        };
        Preview.MouseWheel += (_, e) =>
        {
            if (scene?["crowd"] != null) Send("create.life.zoom", e.Delta > 0 ? "1.2" : "0.83333");
            else if (Editing) Send("zoom", e.Delta > 0 ? "+" : "-");
        };
    }

    private void Schedule(int wait = 1)
    {
        if (scene == null || closed || WindowState == WindowState.Minimized) return;
        frame.Interval = TimeSpan.FromMilliseconds(Math.Max(1, wait));
        frame.Start();
    }

    private void StopStage()
    {
        frame.Stop();
        clock.Stop();
        portraits.Clear();
    }

    private void SetScene(JsonObject? input)
    {
        frame.Stop();
        bool crowd = input?["crowd"] != null;
        bool same = sceneRoute == Route && input != null && scene != null;
        if (!same || !(crowd && scene?["crowd"] != null || input?["track"] != null
            && JsonNode.DeepEquals(input["track"], scene?["track"]))) clock.Restart();
        if (!same)
        {
            dynamicScale = 1;
            fastFrames = 0;
            Preview.Source = null;
        }
        sceneRoute = Route;
        SceneBox.Visibility = input == null ? Visibility.Collapsed : Visibility.Visible;
        scene = input?.DeepClone().AsObject();
        if (scene == null) { clock.Stop(); return; }
        if (!same || scene.Real("yaw") != originalYaw) angle = 0;
        originalYaw = scene.Real("yaw");
        if (angle != 0) scene["yaw"] = originalYaw + angle;
        CaptionText.Text = CaptionOf(scene);
        CaptionText.FontSize = scene.Flag("caption_large") ? 22 : 17;
        Caption.VerticalAlignment = scene.Flag("caption_top") ? VerticalAlignment.Top : VerticalAlignment.Bottom;
        Caption.Visibility = CaptionText.Text.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
        Preview.ToolTip = crowd ? "Clique sur un Mii, déplace la vue ou utilise la molette"
            : Editing ? "Fais glisser pour tourner • Molette pour zoomer" : "Fais glisser pour tourner";
        settle = clock.Elapsed.TotalSeconds + .6;
        // The layout pass must assign a real preview size first. Queue this
        // frame ahead of background thumbnails, even on a static screen.
        int token = generation;
        Dispatcher.InvokeAsync(() => {
            if (token == generation && !closed) RenderFrame();
        }, DispatcherPriority.Loaded);
    }

    private static string CaptionOf(JsonObject cfg)
    {
        string text = cfg.Text("caption");
        return cfg.Flag("stars") ? $"★  {text}  ★" : text;
    }

    // One-shot scheduling avoids both queued frames and constant GPU activity
    // on still screens. Keep the clock in seconds, independent of frame rate.
    private void RenderFrame()
    {
        frame.Stop();
        if (scene == null || closed || !IsVisible || WindowState == WindowState.Minimized) return;
        double w = Stage.ActualWidth, h = Stage.ActualHeight;
        if (w < 1 || h < 1) return;
        double t = clock.Elapsed.TotalSeconds;
        bool live = scene["crowd"] is JsonObject crowd && (crowd.Flag("live") || t < settle);
        bool animate = live || scene["track"] is JsonObject track && (track.Flag("loop") || t < track.Real("duration"));
        bool saving = Saving;
        bool pixel = scene.Text("style") is "gb" or "vb" or "snes" or "nes";
        int quality = saving ? 0 : (page["scene"] as JsonObject)?.Number("quality", 1) ?? 1;
        scene["quality"] = quality;
        scene["saving"] = saving;
        int maximum = quality switch { 0 => 640, 1 => 960, _ => 1536 };
        bool adaptive = animate && !pixel && scene.Flag("adaptive", true);
        int target = saving ? 66 : scene.Number("limit", 1) switch { 0 => 33, 2 => 9, _ => 17 };
        if (live) target = Math.Max(target, quality == 0 ? 50 : 30);
        var dpi = VisualTreeHelper.GetDpi(Preview);
        double scale = Math.Min(dpi.DpiScaleX, maximum / Math.Max(w, h)) * (adaptive ? dynamicScale : 1);
        bool square = Route == "photo" && scene.ContainsKey("alpha_export");
        if (square) w = h = Math.Min(w, h);
        Preview.Stretch = square ? Stretch.Uniform : Stretch.Fill;
        RenderOptions.SetBitmapScalingMode(Preview, pixel ? BitmapScalingMode.NearestNeighbor : BitmapScalingMode.Linear);
        var draw = Stopwatch.StartNew();
        try
        {
            Preview.Source = engine.Render(scene, Math.Max(1, (int)Math.Round(w * scale)),
                Math.Max(1, (int)Math.Round(h * scale)), t);
        }
        catch (Exception ex) { Notify("Aperçu indisponible. " + ex.Message); return; }
        // A paused plaza can still have portraits waiting for the GPU atlas.
        if (!animate && !engine.Pending) return;
        int cost = (int)draw.ElapsedMilliseconds;
        if (adaptive)
        {
            if (cost > target * 1.4) { dynamicScale = Math.Max(.55, dynamicScale - .08); fastFrames = 0; }
            else if (cost < target * .65 && ++fastFrames >= 24) { dynamicScale = Math.Min(1, dynamicScale + .04); fastFrames = 0; }
        }
        Schedule(Math.Max(4, target - cost));
    }

    private Image Portrait(JsonObject item, JsonObject avatar, int side)
    {
        var image = new Image { Width = side, Height = side, Stretch = Stretch.Uniform };
        var spec = new JsonObject {
            ["avatar"] = avatar.DeepClone(), ["view"] = item.Text("view", "head"), ["quiet"] = true,
            ["zoom"] = item.Real("zoom", 1), ["yaw"] = item.Real("yaw"), ["style"] = preferences.Text("style", "satin"),
            ["quality"] = Saving || preferences.Number("quality", 1) == 0 ? 0 : 1,
            ["light"] = preferences.Text("light", "studio"), ["vignette"] = false,
            ["exposure"] = preferences.Real("exposure", 100) / 100, ["fxaa"] = preferences.Flag("fxaa", true),
            ["region"] = preferences.Number("region"), ["display_mode"] = preferences.Number("display_mode"),
            ["retro_scale"] = preferences.Number("retro_scale", 1), ["post"] = preferences.Flag("post", true),
            ["ink_width"] = preferences.Number("ink_width", 100), ["vibrance"] = preferences.Number("vibrance", 65)
        };
        if (spec.Text("style") is "gb" or "vb" or "nes" or "snes")
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        string key = spec.ToJsonString();
        int token = generation;
        if (portraits.TryGetValue(key, out var cached)) image.Source = cached;
        else Dispatcher.InvokeAsync(() =>
        {
            if (token != generation || closed) return;
            try
            {
                if (!portraits.TryGetValue(key, out var value))
                {
                    if (portraits.Count >= 128) portraits.Clear();
                    value = engine.Thumbnail(spec, 144, 144);
                    if (preferences.Flag("disk", true)) portraits[key] = value;
                }
                image.Source = value;
            }
            catch (Exception ex) { Notify("Portrait indisponible. " + ex.Message); }
        }, DispatcherPriority.Background);
        return image;
    }
}
