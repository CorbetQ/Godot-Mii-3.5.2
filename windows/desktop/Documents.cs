using System;
using System.IO;
using System.Linq;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace MiiPlaza;

internal partial class MainWindow
{
    // Only help strings from the compiled catalogue come through here.
    // In particular, do not rewrite Mii names, imported JSON, or captions.
    private static string HelpText(string text)
    {
        if (text.StartsWith("Touche Créer dans la barre du bas") || text.StartsWith("Touche Créer puis un portrait"))
            return "Dans le menu latéral, clique sur Créer puis choisis un portrait. Tu peux aussi importer un fichier Mii Plaza.";
        if (text.StartsWith("Fais glisser ton doigt sur le modèle"))
            return "Fais glisser le modèle pour le tourner. Clique sur une vignette pour appliquer le trait et utilise la molette pour zoomer.";
        if (text.StartsWith("Connecte les deux appareils au même réseau Wi-Fi.") || text.StartsWith("Connecte les téléphones au même réseau."))
            return "Ouvre Partage puis Recevoir. Sélectionne une image QR Plaza ou le fichier .miiplaza transmis par ton ami.";
        if (text.StartsWith("Dans Cinéma, ouvre le panneau audio"))
            return "Dans Cinéma, choisis les acteurs et le décor de chaque plan. Ajoute une légende pour accompagner la scène.";
        if (text.StartsWith("Écoute la séquence avant d’exporter."))
            return "Clique sur Lire pour vérifier l’enchaînement. Enregistre le montage dans Mes projets pour le reprendre plus tard.";
        if (text.StartsWith("Le mode d’économie d’énergie d’Android"))
            return "Le profil Éco peut suivre l’économiseur de batterie de Windows. La scène retrouve ses réglages normaux à la désactivation.";
        if (text.StartsWith("Face2Mii utilise les modèles"))
            return "Moteur 3D en Rust. Interface WPF pour Windows ARM64 et rendu OpenGL ES via ANGLE et Direct3D 11.";
        if (text.StartsWith("Nunito par The Nunito Project Authors"))
            return "Segoe UI pour Windows. Les codes QR Plaza sont générés et lus avec ZXing.Net, sous licence Apache 2.0.";
        return text
            .Replace("Version Android native en Rust et Kotlin avec OpenGL ES.", "Version Windows ARM64 en Rust et C#.")
            .Replace("sélecteur Android", "sélecteur de fichiers de Windows")
            .Replace("Quand le téléphone chauffe", "Économiseur de batterie")
            .Replace("au mode Android. La protection thermique reste active.", "à l’état de la batterie de Windows.")
            .Replace("La poignée en bas déplie la barre de navigation rétractable.", "Réduis le menu latéral pour gagner de la place.")
            .Replace("le texte agrandi et les vibrations", "le texte agrandi et le menu latéral réduit")
            .Replace("Ajouter du son", "Monter les plans")
            .Replace("La musique de l’application et la piste sonore du film se règlent séparément.", "Sur Windows, le bouton GIF exporte un film animé sans son. La piste audio et le MP4 sont disponibles sur Android.")
            .Replace("L’autre téléphone ouvre Recevoir pour scanner ou importer une image.", "Le destinataire ouvre Recevoir pour importer une image.")
            .Replace("la caméra, une image ou un fichier", "une image ou un fichier")
            .Replace("Utiliser le Wi-Fi local", "Importer une image ou un fichier")
            .Replace("Wi-Fi local", "Réception sous Windows")
            .Replace("Compare les codes affichés sur les deux appareils. En cas de différence, refuse. ", "")
            .Replace("Afficher le code de connexion ne suffit pas à valider un transfert.", "Les QR Plaza transportent un Mii, une tenue ou une animation.")
            .Replace("exporte le pack ou joins-le à ta carte PlazaPass", "exporte le pack dans un fichier")
            .Replace("Échanger une carte PlazaPass", "PlazaPass (Android)")
            .Replace("Touche ", "Clique sur ")
            .Replace("touche ", "clique sur ");
    }

    private static BitmapSource? Figure(string key)
    {
        if (key.Length is 0 or > 30 || !key.All(c => char.IsAsciiLetterOrDigit(c) || c == '-')) return null;
        string file = System.IO.Path.Combine(AppContext.BaseDirectory, "assets", "art", "book", key + ".png");
        if (!File.Exists(file)) return null;
        var bitmap = new BitmapImage(new Uri(file));
        bitmap.Freeze();
        return bitmap;
    }

    // Use the system printer selector so this also works with Microsoft Print
    // to PDF when installed. Never send a personal Mii to a default printer.
    private void PrintDocument(JsonObject request)
    {
        var dialog = new PrintDialog();
        if (dialog.ShowDialog() != true) return;
        var document = new FlowDocument {
            FontFamily = new FontFamily("Segoe UI"), FontSize = 15, PagePadding = new Thickness(45),
            PageWidth = dialog.PrintableAreaWidth, PageHeight = dialog.PrintableAreaHeight,
            ColumnWidth = dialog.PrintableAreaWidth, TextAlignment = TextAlignment.Left,
            Foreground = new SolidColorBrush(ColorOf("172332")), Background = Brushes.White
        };
        var accent = Tone("Primary");
        void Heading(string label, bool newPage = false)
        {
            document.Blocks.Add(new Paragraph(new Run(label)) {
                FontWeight = FontWeights.Bold, Foreground = accent, FontSize = newPage ? 24 : 19,
                Margin = new Thickness(0, 15, 0, 6), KeepWithNext = true,
                BreakPageBefore = newPage && document.Blocks.Count > 0
            });
        }
        void Note(string label) => document.Blocks.Add(new Paragraph(new Run(label)) { Margin = new Thickness(0, 0, 0, 6) });
        void Illustration(BitmapSource bitmap, int height) =>
            document.Blocks.Add(new BlockUIContainer(new Image {
                Source = bitmap, Height = height, Stretch = Stretch.Uniform
            }) { Margin = new Thickness(0, 7, 0, 8) });

        if (request["pages"] is JsonArray chapters)
        {
            foreach (var chapter in chapters.OfType<JsonObject>())
            {
                Heading("Mii Plaza   /   " + HelpText(chapter.Text("title")), true);
                if (Figure(chapter.Text("figure")) is BitmapSource picture) Illustration(picture, 170);
                if (chapter["steps"] is JsonArray steps)
                    foreach (var pair in steps.OfType<JsonArray>())
                    {
                        Heading(HelpText(pair[0]!.ToString()));
                        Note(HelpText(pair[1]!.ToString()));
                    }
                Heading("À retenir");
                Note(HelpText(chapter.Text("tip")));
            }
        }
        else if (request["steps"] is JsonArray steps && request["avatar"] is JsonObject avatar)
        {
            Heading("Mii Plaza   /   " + request.Text("title"), true);
            Note(request.Text("path"));
            Illustration(engine.Thumbnail(new JsonObject {
                ["avatar"] = avatar.DeepClone(), ["view"] = "head", ["quality"] = 1
            }, 400, 400), 145);
            int i = 0;
            foreach (var step in steps.OfType<JsonObject>())
            {
                Heading($"{++i:00}   {step.Text("title")}");
                if (step["grid"] is JsonObject guide)
                {
                    int cols = guide.Number("cols"), rows = guide.Number("rows");
                    var matrix = new UniformGrid { Columns = cols, Rows = rows, Width = cols * 21, Height = rows * 17,
                        HorizontalAlignment = HorizontalAlignment.Left };
                    for (int j = 0; j < guide.Number("count"); j++)
                        matrix.Children.Add(new Border {
                            Margin = new Thickness(1), CornerRadius = new CornerRadius(3),
                            Background = j == guide.Number("at") ? accent : new SolidColorBrush(ColorOf("dfe6ee"))
                        });
                    document.Blocks.Add(new BlockUIContainer(matrix) { Margin = new Thickness(0, 0, 0, 8) });
                }
                if (step["rows"] is not JsonArray details) continue;
                foreach (var pair in details.OfType<JsonArray>())
                {
                    var paragraph = new Paragraph { Margin = new Thickness(0, 0, 0, 3) };
                    if (pair.Count > 2)
                        paragraph.Inlines.Add(new InlineUIContainer(new Border {
                            Width = 14, Height = 14, CornerRadius = new CornerRadius(4), Margin = new Thickness(0, 0, 7, 0),
                            Background = new SolidColorBrush(ColorOf(pair[2]!.ToString())), BorderThickness = new Thickness(.6),
                            BorderBrush = Brushes.Gray
                        }));
                    paragraph.Inlines.Add(new Bold(new Run(pair[0]!.ToString() + "   ")));
                    paragraph.Inlines.Add(new Run(pair[1]!.ToString()));
                    document.Blocks.Add(paragraph);
                }
            }
        }
        if (document.Blocks.Count == 0) throw new InvalidDataException("Aucune page à imprimer.");
        dialog.PrintDocument(((IDocumentPaginatorSource)document).DocumentPaginator, "Mii Plaza");
    }
}
