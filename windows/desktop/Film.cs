using System;
using System.IO;
using System.Linq;
using System.Text.Json.Nodes;
using System.Threading.Tasks;
using System.Windows.Threading;

namespace MiiPlaza;

internal partial class MainWindow
{
    private bool exporting, cancelFilm, closeAfterExport;

    // Draw and write one frame per dispatcher turn. Navigating away, closing
    // the window or pressing Escape leaves any existing destination intact.
    private async Task ExportFilm(JsonObject job)
    {
        if (exporting || job.Text("format") != "gif") return;
        int token = generation;
        string? temp = null;
        try
        {
            if (job["shots"] is not JsonArray { Count: >= 1 and <= 3 } shots || scene == null)
                throw new InvalidDataException("Aucun plan à exporter.");
            var lengths = shots.Select(shot => (shot?["track"] as JsonObject)?.Number("duration") ?? 0).ToArray();
            if (lengths.Any(n => n is < 1 or > 12) || lengths.Sum() * GifWriter.Fps > GifWriter.Limit)
                throw new InvalidDataException("La durée du film doit être comprise entre 1 et 12 secondes.");
            if (ExportPath($"Mii-Plaza-{DateTime.Now:yyyyMMdd-HHmmss}.gif") is not string path) return;
            exporting = true;
            cancelFilm = false;
            int total = lengths.Sum() * GifWriter.Fps, index = 0;
            const int side = GifWriter.Side;
            var buffer = new byte[side * side * 4];
            temp = Path.Combine(Path.GetDirectoryName(path)!, Path.GetRandomFileName());
            using (var stream = new FileStream(temp, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                var movie = new GifWriter(stream);
                for (int i = 0; i < shots.Count; i++)
                {
                    var shot = shots[i]!.AsObject();
                    foreach (string key in new[] { "style", "post", "bloom", "ao", "shadow", "fxaa", "vignette",
                        "vibrance", "ink_width", "region", "display_mode", "retro_scale", "exposure" })
                        if (scene[key] != null && shot[key] == null) shot[key] = scene[key]!.DeepClone();
                    for (int j = 0; j < lengths[i] * GifWriter.Fps; j++)
                    {
                        if (index % 3 == 0) Notify($"Création du GIF • {100 * index / total} %   Échap pour annuler");
                        await Dispatcher.Yield(DispatcherPriority.Background);
                        if (cancelFilm || closed || token != generation)
                        {
                            Notify("Export du GIF annulé");
                            return;
                        }
                        var bitmap = engine.Render(shot, side, side, (double)j / GifWriter.Fps);
                        Captioned(shot, bitmap).CopyPixels(buffer, side * 4, 0);
                        movie.Frame(buffer);
                        index++;
                    }
                }
                movie.Finish();
            }
            File.Move(temp, path, true);
            temp = null;
            Notify("GIF enregistré • " + Path.GetFileName(path));
        }
        catch (Exception ex) { Notify("Export GIF impossible. " + ex.Message); }
        finally
        {
            if (temp != null)
            {
                try { File.Delete(temp); }
                catch (Exception ex) { Notify("Fichier temporaire à supprimer. " + ex.Message); }
            }
            exporting = false;
            if (closeAfterExport) Close();
            else if (!closed && token == generation) Schedule();
        }
    }
}
