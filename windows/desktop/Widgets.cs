using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace MiiPlaza;

internal partial class MainWindow
{
    private readonly Dictionary<string, ImageBrush> glyphs = new();
    private enum TileKind { Normal, Tab, Grid, Row, Hero }
    private Brush Tone(string key) => (Brush)Resources[key];

    private static Color ColorOf(string hex)
    {
        if (uint.TryParse(hex.TrimStart('#'), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out uint n))
            return Color.FromArgb((byte)(hex.TrimStart('#').Length == 8 ? n >> 24 : 255),
                (byte)(n >> 16), (byte)(n >> 8), (byte)n);
        return Colors.Transparent;
    }

    private void Palette()
    {
        bool dark = page.Flag("dark"), contrast = page.Flag("contrast");
        var chosen = ColorOf(page.Text("accent", "df1835"));
        static Color Mix(Color a, Color b, double f) => Color.FromRgb(
            (byte)(a.R + (b.R - a.R) * f), (byte)(a.G + (b.G - a.G) * f), (byte)(a.B + (b.B - a.B) * f));
        Color primary = chosen.G * .7 + chosen.R * .22 + chosen.B * .08 > 125
            ? Mix(chosen, Colors.Black, .35) : chosen;
        void Set(string key, Color color)
        {
            var brush = new SolidColorBrush(color);
            brush.Freeze();
            Resources[key] = brush;
        }
        Color ink = contrast ? (dark ? Colors.White : Colors.Black) : ColorOf(dark ? "f8f9ff" : "182233");
        var card = ColorOf(dark ? "222937" : "ffffff");
        Set("Paper", ColorOf(dark ? "151923" : "f2f5fa"));
        Set("Card", card);
        Set("Ink", ink);
        Set("Muted", contrast ? ink : ColorOf(dark ? "c1cadc" : "536178"));
        Set("Edge", contrast ? ink : ColorOf(dark ? "434c5f" : "dae2ed"));
        Set("Primary", primary);
        Set("Tint", Mix(card, chosen, dark ? .19 : .09));
        Set("Accent", contrast ? ink : dark ? Mix(chosen, Colors.White, .62) : Mix(primary, Colors.Black, .14));
    }

    private TextBlock LabelText(string title, double size = 15, bool bold = false, Brush? ink = null) =>
        new() {
            Text = title, FontSize = size * (page.Flag("reading") ? 1.15 : 1),
            FontWeight = bold ? FontWeights.SemiBold : FontWeights.Normal,
            Foreground = ink ?? Tone("Ink"), VerticalAlignment = VerticalAlignment.Center,
            TextWrapping = TextWrapping.Wrap
        };

    private FrameworkElement Symbol(string icon, int side, Brush color)
    {
        if (icon.Length > 0 && icon.All(c => char.IsAsciiLetterOrDigit(c) || c == '_'))
        {
            if (!glyphs.TryGetValue(icon, out var glyph))
            {
                string file = Path.Combine(AppContext.BaseDirectory, "assets", "art", "rouge", icon + ".png");
                if (!File.Exists(file)) return LabelText("•", side, true, color);
                var bitmap = new BitmapImage(new Uri(file));
                bitmap.Freeze();
                glyph = new ImageBrush(bitmap);
                glyph.Freeze();
                glyphs[icon] = glyph;
            }
            return new Border { Background = color, OpacityMask = glyph, Width = side, Height = side,
                VerticalAlignment = VerticalAlignment.Center };
        }
        return LabelText("•", side, true, color);
    }

    // Device-specific commands stay on Android. Never offer a camera,
    // a proximity transfer, or an APK installer on Windows.
    private bool DesktopItem(JsonObject data)
    {
        string action = data.Text("action"), arg = data.Text("arg");
        if (action == "go" && arg is "share.face" or "share.pass" or "share.local") return false;
        if (action is "pref.haptic" or "pref.rotate" or "create.film.mixer"
            or "share.local") return false;
        if (action == "create.film.export" && arg != "gif") return false;
        if (action == "share.pick" && arg is "camera" or "nearby") return false;
        if (action == "share.qr" && arg == "console") return false;
        if (action == "share.inspect.mode" && arg is "4" or "5") return false;
        if (action is "share.png" or "share.file" && arg == "share") return false;
        return data.Text("type") != "section" || data.Text("label") != "Retour haptique";
    }

    private string CaptionFor(JsonObject data) => data.Text("action") switch
    {
        "pref.collapse" => "Réduire le menu latéral",
        "go" when data.Text("arg") == "share.update" => "Versions sur GitHub",
        "share.guide" => "Imprimer la fiche ou l’enregistrer en PDF",
        "book.pdf" => "Imprimer ou enregistrer en PDF",
        "create.party.next" when data.Text("label") == "Passer le téléphone" => "Passer au deuxième joueur",
        "share.pick" when data.Text("arg") == "image" => "Lire un code QR dans une image",
        _ => data.Text("label") switch
        {
            var s when Route.StartsWith("help.", StringComparison.Ordinal) => HelpText(s),
            "Cinq essais chacun. Passe le téléphone au deuxième joueur après ton dernier essai."
                => "Cinq essais chacun. Laisse la main au deuxième joueur après ton dernier essai.",
            "Mii Plaza, tenues, animations, Wii U, 3DS et Switch 2." => "Mii Plaza, tenues et animations.",
            "Le fichier et le QR Plaza contiennent le profil et la tenue. Le Wi-Fi local retire le surnom et l’anniversaire."
                => "Le fichier et le QR Plaza contiennent le profil et la tenue.",
            "Adapte la hauteur de l’image à la région. La cadence du téléphone reste indépendante."
                => "Adapte la hauteur de l’image à la région. La cadence d’affichage reste indépendante.",
            "Utilise la poignée au bas de l’écran pour afficher ou replier la navigation."
                => "Survole une icône pour lire son nom. Le menu se réduit aussi dans une fenêtre étroite.",
            "Quand Android économise la batterie, l’aperçu passe en Éco et les animations ralentissent. Ton profil est ensuite rétabli."
                => "L’aperçu passe en mode Éco pendant l’économie de batterie de Windows.",
            "Le profil choisi reste actif en mode économie d’énergie. La protection contre la surchauffe reste active."
                => "Le profil choisi reste actif pendant l’économie de batterie de Windows.",
            var s when data.Text("type") == "text" && s.Contains("Une copie de secours sera conservée sur ce téléphone.")
                => s.Replace("sur ce téléphone.", "sur cet ordinateur."),
            var s => s
        }
    };

    private FrameworkElement? Build(JsonObject data)
    {
        string label = CaptionFor(data), type = data.Text("type");
        switch (type)
        {
            case "section":
            case "text":
                bool heading = type == "section";
                var text = LabelText(label, heading ? 18 : 15, heading, Tone(heading ? "Ink" : "Muted"));
                text.Margin = heading ? new Thickness(5, 14, 5, 6) : new Thickness(5, 6, 5, 9);
                return text;
            case "grid":
            case "row":
            case "tabs":
                var cells = data.Children().Where(DesktopItem).ToList();
                if (Route == "home" && type == "grid" && cells.Count == 7)
                    cells.Add(new JsonObject { ["label"] = "Cinéma", ["action"] = "go",
                        ["arg"] = "create.cinema", ["icon"] = "gallery" });
                if (cells.Count == 0) return null;
                int columns = Math.Clamp(data.Number("columns", cells.Count), 1, Math.Min(cells.Count, 16));
                bool tiny = columns >= 12 && cells.All(c => c.Text("type") == "swatch");
                var kind = type == "grid" ? TileKind.Grid : type == "tabs" ? TileKind.Tab : TileKind.Row;
                Panel group = type == "tabs" ? new WrapPanel() : new UniformGrid { Columns = columns };
                if (tiny) group.MaxWidth = 390;
                foreach (var item in cells)
                    group.Children.Add(item.Text("type") == "swatch" ? Swatch(item, tiny) : Tile(item, kind));
                return group;
            case "slider": return Adjust(data);
            case "input": return EditText(data);
            case "toggle": return Switch(data);
            case "image":
            case "console_capture": return DocumentImage(data);
            case "button": return Tile(data, TileKind.Normal);
            default: return null;
        }
    }

    private Button Tile(JsonObject data, TileKind kind)
    {
        string label = CaptionFor(data), detail = data.Text("detail"), icon = data.Text("icon");
        if (data.Text("arg") == "create.party") detail = "Cinq duels à deux sur cet ordinateur";
        bool primary = data.Flag("primary"), selected = data.Flag("selected");
        bool compact = kind is TileKind.Row or TileKind.Tab;
        bool grid = kind == TileKind.Grid, hero = kind == TileKind.Hero;
        bool home = grid && Route == "home";
        Brush fg = primary ? Brushes.White : Tone(selected ? "Accent" : "Ink");
        var content = new DockPanel();
        var button = new Button {
            Content = content, IsEnabled = data.Flag("enabled", true) && !data.Flag("disabled"),
            Margin = new Thickness(3), Padding = new Thickness(compact || grid ? 6 : 14, compact ? 6 : 10, compact || grid ? 6 : 14, compact ? 6 : 10),
            MinHeight = home ? 91 : hero ? 54 : compact ? 40 : 49,
            BorderBrush = Tone(selected ? "Accent" : primary ? "Primary" : "Edge"),
            BorderThickness = new Thickness(selected ? 2 : 1),
            Background = Tone(primary ? "Primary" : selected ? "Tint" : "Card")
        };
        bool center = grid || compact || hero || primary;
        FrameworkElement? decoration = null;
        if (data["avatar"] is JsonObject avatar) decoration = Portrait(data, avatar, grid ? 96 : 56);
        else if (icon != "")
            decoration = Symbol(icon, home ? 31 : compact ? 17 : 23, primary ? Brushes.White : Tone("Accent"));
        if (decoration != null)
        {
            DockPanel.SetDock(decoration, grid ? Dock.Top : Dock.Left);
            decoration.Margin = grid ? new Thickness(0, 3, 0, 7) : new Thickness(0, 0, 9, 0);
            content.Children.Add(decoration);
        }
        var copy = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        var title = LabelText(label, hero ? 18 : home ? 16 : compact ? 14 : 15, true, fg);
        if (center) title.TextAlignment = TextAlignment.Center;
        copy.Children.Add(title);
        if (detail != "")
        {
            var sub = LabelText(detail, 13, false, primary ? Brushes.White : Tone("Muted"));
            sub.Margin = new Thickness(0, 3, 0, 0);
            if (center) sub.TextAlignment = TextAlignment.Center;
            copy.Children.Add(sub);
        }
        content.Children.Add(copy);
        AutomationProperties.SetName(button, label);
        if (detail.Length != 0) AutomationProperties.SetHelpText(button, detail);
        button.Click += (_, _) => Send(data.Text("action"), data.Text("arg"));
        return button;
    }

    private Button Swatch(JsonObject data, bool tiny)
    {
        string label = data.Text("label");
        var shade = ColorOf(data.Text("color"));
        bool active = data.Flag("selected");
        var sample = new Border {
            Background = new SolidColorBrush(shade), Height = tiny ? 24 : 35,
            CornerRadius = new CornerRadius(tiny ? 0 : 9), BorderBrush = Tone("Edge"),
            BorderThickness = new Thickness(.6)
        };
        if (active || shade.A == 0)
        {
            var mark = LabelText(active ? "✓" : "∅", 17, true,
                shade.A > 0 && shade.R + shade.G * 2 + shade.B < 480 ? Brushes.White : Tone("Ink"));
            mark.TextAlignment = TextAlignment.Center;
            sample.Child = mark;
        }
        var b = new Button {
            Padding = new Thickness(tiny ? 0 : 3), Margin = new Thickness(tiny ? 0 : 2),
            MinHeight = tiny ? 18 : 42, ToolTip = label, Content = sample,
            BorderBrush = Tone(active ? "Accent" : "Edge"), BorderThickness = new Thickness(active ? 2 : tiny ? 0 : 1)
        };
        AutomationProperties.SetName(b, label);
        b.Click += (_, _) => Send(data.Text("action"), data.Text("arg"));
        return b;
    }

    private FrameworkElement Switch(JsonObject data)
    {
        bool on = data.Flag("value");
        var box = new DockPanel();
        var track = new Border {
            Width = 45, Height = 25, CornerRadius = new CornerRadius(14),
            Background = Tone(on ? "Primary" : "Muted"),
            Child = new Border {
                Width = 19, Height = 19, CornerRadius = new CornerRadius(10), Background = Brushes.White,
                Margin = new Thickness(3), HorizontalAlignment = on ? HorizontalAlignment.Right : HorizontalAlignment.Left
            }
        };
        DockPanel.SetDock(track, Dock.Right);
        box.Children.Add(track);
        var name = LabelText(CaptionFor(data), 15, true);
        name.Margin = new Thickness(0, 0, 12, 0);
        box.Children.Add(name);
        var button = new Button { Content = box, Margin = new Thickness(3), MinHeight = 51 };
        AutomationProperties.SetName(button, name.Text + (on ? " activé" : " désactivé"));
        button.Click += (_, _) => Send(data.Text("action"), on ? "false" : "true");
        return button;
    }

    private FrameworkElement Adjust(JsonObject data)
    {
        var box = new StackPanel { Margin = new Thickness(7, 9, 7, 8) };
        string name = data.Text("label");
        int initial = data.Number("value");
        var heading = new DockPanel();
        var reading = LabelText(initial.ToString(), 15, true, Tone("Accent"));
        DockPanel.SetDock(reading, Dock.Right);
        heading.Children.Add(reading);
        heading.Children.Add(LabelText(name, 15, true));
        box.Children.Add(heading);
        var bar = new Slider {
            Minimum = data.Number("min"), Maximum = data.Number("max"), Value = initial,
            TickFrequency = 1, IsSnapToTickEnabled = true, IsMoveToPointEnabled = true,
            Margin = new Thickness(0, 6, 0, 0)
        };
        AutomationProperties.SetName(bar, name);
        void Commit()
        {
            if ((int)bar.Value != initial) Send(data.Text("action"), ((int)bar.Value).ToString(CultureInfo.InvariantCulture));
        }
        bar.ValueChanged += (_, _) => reading.Text = ((int)bar.Value).ToString();
        bar.AddHandler(Mouse.PreviewMouseUpEvent, new MouseButtonEventHandler((_, _) => Commit()), true);
        bar.KeyUp += (_, _) => Commit();
        box.Children.Add(bar);
        return box;
    }

    private FrameworkElement EditText(JsonObject data)
    {
        var box = new StackPanel { Margin = new Thickness(4, 7, 4, 6) };
        string label = data.Text("label"), action = data.Text("action");
        box.Children.Add(LabelText(label, 14, true, Tone("Muted")));
        var field = new TextBox {
            Background = Tone("Card"), Foreground = Tone("Ink"), CaretBrush = Tone("Ink"),
            Padding = new Thickness(9, 7, 9, 7), Text = data.Text("value"),
            VerticalContentAlignment = VerticalAlignment.Center, BorderBrush = Tone("Edge"), MinHeight = 42
        };
        fields[field] = (action, field.Text);
        AutomationProperties.SetName(field, label);
        var commit = new Button { Content = "✓", Margin = new Thickness(6, 0, 0, 0), ToolTip = "Valider (Entrée)" };
        AutomationProperties.SetName(commit, "Valider " + label);
        commit.Click += (_, _) => Send(action, field.Text);
        field.KeyDown += (_, e) => { if (e.Key == Key.Enter) { e.Handled = true; Send(action, field.Text); } };
        var line = new DockPanel { Margin = new Thickness(0, 5, 0, 0) };
        DockPanel.SetDock(commit, Dock.Right);
        line.Children.Add(commit);
        line.Children.Add(field);
        box.Children.Add(line);
        return box;
    }
}
