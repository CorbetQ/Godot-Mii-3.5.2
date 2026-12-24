using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;

namespace MiiPlaza;

internal static class Field
{
    internal static string Text(this JsonObject o, string key, string fallback = "") =>
        o[key] is JsonValue v ? v.ToString() : fallback;

    internal static bool Flag(this JsonObject o, string key, bool fallback = false) =>
        o[key] is JsonValue v && v.TryGetValue<bool>(out var b) ? b : fallback;

    internal static int Number(this JsonObject o, string key, int fallback = 0) =>
        int.TryParse(o.Text(key), NumberStyles.Integer, CultureInfo.InvariantCulture, out var i) ? i : fallback;

    internal static double Real(this JsonObject o, string key, double fallback = 0) =>
        double.TryParse(o.Text(key), NumberStyles.Float, CultureInfo.InvariantCulture, out var d)
            && double.IsFinite(d) ? d : fallback;

    internal static IEnumerable<JsonObject> Children(this JsonObject o) =>
        (o["items"] as JsonArray)?.OfType<JsonObject>() ?? Enumerable.Empty<JsonObject>();

    internal static JsonObject Read(string json) =>
        JsonNode.Parse(json) as JsonObject ?? throw new FormatException("Document non reconnu.");
}

// The Rust session owns navigation, changes to the draft and persistence. The
// window holds transient UI state only. Everything runs on the EGL owner thread.
internal partial class MainWindow : Window
{
    private readonly Engine engine;
    private readonly Music music = new();
    private readonly DispatcherTimer toast = new() { Interval = TimeSpan.FromSeconds(4) };
    private readonly DispatcherTimer game = new();
    private readonly Dictionary<TextBox, (string action, string original)> fields = new();
    private JsonObject page = new(), preferences = new();
    private string Route => page.Text("route");
    private bool Editing => Route is "editor" or "dressing" && scene != null;
    private bool closed, stacked, collapsed;
    private string lastStyle = "satin";
    private int generation;

    internal MainWindow(Engine engine)
    {
        this.engine = engine;
        InitializeComponent();
        var area = SystemParameters.WorkArea;
        Width = Math.Min(Width, area.Width);
        Height = Math.Min(Height, area.Height);
        toast.Tick += (_, _) => { toast.Stop(); Notice.Visibility = Visibility.Collapsed; };
        game.Tick += (_, _) => { game.Stop(); Send("create.game.tick"); };
        GoBack.Click += (_, _) => Send("back");
        Loaded += (_, _) => Send("");
        SizeChanged += (_, _) => LayoutPage();
        PreviewKeyDown += OnKey;
        Closed += (_, _) =>
        {
            closed = true;
            toast.Stop();
            game.Stop();
            StopStage();
            music.Dispose();
        };
        Closing += (_, e) =>
        {
            if (exporting)
            {
                closeAfterExport = cancelFilm = e.Cancel = true;
                return;
            }
            if (!Editing) return;
            var result = MessageBox.Show(this, "Garder le brouillon pour la prochaine ouverture ?",
                "Quitter Mii Plaza", MessageBoxButton.YesNoCancel, MessageBoxImage.Question);
            if (result == MessageBoxResult.Cancel) { e.Cancel = true; return; }
            Send(result == MessageBoxResult.Yes ? "keep" : "discard");
            e.Cancel = Editing;
        };
        SetupStage();
    }

    private void OnKey(object sender, KeyEventArgs e)
    {
        bool ctrl = Keyboard.Modifiers == ModifierKeys.Control;
        if (e.Key == Key.Escape && exporting) cancelFilm = true;
        else if (e.Key == Key.Escape && e.OriginalSource is TextBox box && fields.TryGetValue(box, out var input))
        {
            box.Text = input.original;
            Keyboard.ClearFocus();
        }
        else if (Route != "home" && (e.Key == Key.Escape || e.SystemKey == Key.Left && Keyboard.Modifiers == ModifierKeys.Alt))
            Send("back");
        else if (Editing && ctrl && e.Key == Key.S) Send("save");
        else if (Editing && ctrl && e.Key == Key.Z && e.OriginalSource is not TextBox) Send("undo");
        else if (Editing && ctrl && e.Key == Key.Y && e.OriginalSource is not TextBox) Send("redo");
        else return;
        e.Handled = true;
    }

    private void Notify(string message)
    {
        if (string.IsNullOrWhiteSpace(message)) return;
        toast.Stop();
        NoticeText.Text = message;
        Notice.Visibility = Visibility.Visible;
        toast.Start();
    }

    // Inline fields use Enter or the check button. Flush unfinished edits
    // before navigation and save, so clicking Save also commits a typed name.
    internal void Send(string action, string arg = "")
    {
        if (closed) return;
        try
        {
            if (action is not ("discard" or "create.game.tick"))
            {
                JsonObject? pending = null;
                foreach (var (box, field) in fields)
                {
                    if (field.original == box.Text || field.action == action) continue;
                    pending = engine.Step(field.action, box.Text);
                }
                if (pending != null && action.StartsWith("native.", StringComparison.Ordinal)) ShowPage(pending);
            }
            if (Native(action, arg)) return;
            if (action is "create.photo.play" or "create.photo.slow" or "create.photo.rotate" or "create.photo.freeze")
                arg = ((long)clock.Elapsed.TotalMilliseconds).ToString(CultureInfo.InvariantCulture);
            var next = engine.Step(action, arg);
            ShowPage(next);
            Notify(next.Text("toast"));
            if (next["effect"] is JsonObject effect)
                Native(effect.Text("action"), effect.Text("arg"));
        }
        catch (Exception ex)
        {
            Notify("Opération impossible. " + ex.Message);
            if (page.Count == 0) Heading.Text = "Démarrage interrompu";
        }
    }

    private void ShowPage(JsonObject next)
    {
        game.Stop();
        double offset = page.Text("id") == next.Text("id") ? Feed.VerticalOffset : 0;
        var token = ++generation;
        page = next;
        preferences = page["settings"] as JsonObject ?? new();
        if (!preferences.Flag("disk", true)) portraits.Clear();
        fields.Clear();
        Items.Children.Clear();
        Pinned.Children.Clear();
        Hero.Children.Clear();
        Palette();
        SetScene(next["scene"] as JsonObject);
        Heading.Text = Route == "home" ? "Accueil" : next.Text("title");
        Description.Text = next.Text("subtitle") == "Duel sur un téléphone" ? "Duel sur le même ordinateur" : next.Text("subtitle");
        Description.Visibility = Description.Text.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        GoBack.Visibility = next.Flag("back", true) ? Visibility.Visible : Visibility.Collapsed;
        Navigation();
        LayoutPage(true);
        foreach (var data in next.Children())
        {
            if (!DesktopItem(data)) continue;
            var element = Build(data);
            if (element == null) continue;
            var sticky = Editing && !stacked && data.Children().FirstOrDefault()?.Text("action") == "undo";
            (sticky ? Pinned : Items).Children.Add(element);
        }
        if (page["hero"] is JsonObject hero)
        {
            var control = Tile(hero, TileKind.Hero);
            control.Margin = new Thickness(0, 10, 0, 0);
            Hero.Children.Add(control);
        }
        Dispatcher.InvokeAsync(() => {
            if (generation == token) Feed.ScrollToVerticalOffset(offset);
        }, DispatcherPriority.Loaded);
        int ms = next.Number("delay_ms");
        if (ms > 0)
        {
            game.Interval = TimeSpan.FromMilliseconds(ms);
            game.Start();
        }
        try { music.Show(page); }
        catch (Exception ex) { Notify("Musique indisponible. " + ex.Message); }
    }

    private void LayoutPage(bool refresh = false)
    {
        if (!IsLoaded || page.Count == 0) return;
        bool narrow = ActualWidth < 1040 || preferences.Flag("collapse");
        bool vertical = scene != null && ActualWidth < 880 && ActualHeight >= 650;
        if (!refresh && narrow == collapsed && vertical == stacked) return;
        if (narrow != collapsed) DrawRail(narrow);
        collapsed = narrow;
        stacked = vertical;
        bool pair = scene != null && !stacked;
        bool expanded = scene?.Number("height") >= 1200;
        ImageColumn.Width = pair ? new GridLength(expanded ? 2 : .94, GridUnitType.Star) : new GridLength(0);
        ImageRow.Height = stacked ? new GridLength(expanded ? 1.65 : .83, GridUnitType.Star) : new GridLength(0);
        Grid.SetRowSpan(SceneBox, stacked ? 1 : 2);
        Grid.SetColumnSpan(SceneBox, stacked ? 2 : 1);
        Grid.SetRow(Controls, stacked ? 1 : 0);
        Grid.SetRowSpan(Controls, stacked ? 1 : 2);
        Controls.MaxWidth = scene == null ? 950 : double.PositiveInfinity;
        SceneBox.Margin = stacked ? new Thickness(0, 0, 7, 14) : new Thickness(0, 0, 17, 0);
    }

    private void DrawRail(bool compact)
    {
        MenuItems.Children.Clear();
        Logo.Children.Clear();
        Rail.Width = compact ? 78 : 205;
        var badge = new Border {
            Background = Tone("Primary"), CornerRadius = new CornerRadius(14),
            Width = 42, Height = 42, Child = Symbol("brand", 29, Brushes.White)
        };
        Logo.Children.Add(badge);
        if (!compact)
        {
            var name = LabelText("Mii Plaza", 22, true);
            name.Margin = new Thickness(10, 0, 0, 0);
            Logo.Children.Add(name);
        }
        string active = page.Text("nav", Route);
        foreach (var (key, icon, label) in new (string, string, string)[] {
            ("home","home","Accueil"), ("library","library","Bibliothèque"), ("new","plus","Créer"),
            ("life","gallery","Ma Plaza"), ("photo","photo","Studio photo"), ("games","arcade","Arcade"),
            ("share","share","Partage"), ("tools","search","Tous les outils"), ("settings","settings","Réglages")
        })
        {
            bool selected = key == active;
            var color = Tone(selected ? "Accent" : "Ink");
            var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = compact
                ? HorizontalAlignment.Center : HorizontalAlignment.Left };
            row.Children.Add(Symbol(icon, 22, color));
            if (!compact)
            {
                var text = LabelText(label, 14, selected, color);
                text.Margin = new Thickness(11, 0, 0, 0);
                row.Children.Add(text);
            }
            var b = new Button {
                Content = row, ToolTip = label, MinHeight = 48, BorderThickness = new Thickness(0),
                Background = selected ? Tone("Tint") : Brushes.Transparent,
                Margin = new Thickness(0, key == "life" || key == "tools" ? 14 : 1, 0, 1)
            };
            AutomationProperties.SetName(b, label);
            b.Click += (_, _) => Send("go", key);
            MenuItems.Children.Add(b);
        }
    }

    private void Navigation()
    {
        // Keep the draft and destructive confirmations modal just as on Android.
        Rail.Visibility = page["nav"] != null ? Visibility.Visible : Visibility.Collapsed;
        if (Rail.Visibility == Visibility.Visible) DrawRail(collapsed);
        Shortcuts.Children.Clear();
        if (scene == null) return;
        string style = scene.Text("style", "satin");
        if (Route == "photo" && scene.ContainsKey("alpha_export") && style != preferences.Text("style", "satin"))
            return; // the Studio controls already override the global style
        bool rtx = style == "rtx";
        if (!rtx) lastStyle = style;
        var toggle = new Button {
            Content = LabelText(rtx ? "✓  RTX" : "RTX", 14, true, rtx ? Brushes.White : Tone("Ink")),
            Background = rtx ? Tone("Primary") : Tone("Card"), ToolTip = rtx ? "Revenir au style précédent" : "Activer le rendu RTX"
        };
        AutomationProperties.SetName(toggle, toggle.ToolTip.ToString());
        toggle.Click += (_, _) => Send("pref.style", rtx ? lastStyle : "rtx");
        Shortcuts.Children.Add(toggle);
    }
}
