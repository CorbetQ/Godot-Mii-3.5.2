using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using ZXing;
using ZXing.QrCode;
using ZXing.QrCode.Internal;

namespace MiiPlaza;

internal partial class MainWindow
{
    internal static byte[] Png(BitmapSource image)
    {
        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(image));
        using var buffer = new MemoryStream();
        encoder.Save(buffer);
        return buffer.ToArray();
    }

    private static BitmapSource Decode(byte[] bytes, int side)
    {
        using var stream = new MemoryStream(bytes, false);
        var decoder = BitmapDecoder.Create(stream, BitmapCreateOptions.DelayCreation, BitmapCacheOption.None);
        if (decoder is not (PngBitmapDecoder or JpegBitmapDecoder or BmpBitmapDecoder))
            throw new InvalidDataException("Choisis un fichier PNG, JPEG ou BMP.");
        var metadata = decoder.Frames.First();
        int w = metadata.PixelWidth, h = metadata.PixelHeight;
        if (w < 1 || h < 1 || w > 16384 || h > 16384 || (long)w * h > 64_000_000)
            throw new InvalidDataException("Image trop grande. Choisis une image de moins de 64 mégapixels.");
        stream.Position = 0;
        var source = new BitmapImage();
        source.BeginInit();
        source.StreamSource = stream;
        source.CacheOption = BitmapCacheOption.OnLoad;
        if (Math.Max(w, h) > side)
        {
            if (w > h) source.DecodePixelWidth = side;
            else source.DecodePixelHeight = side;
        }
        source.EndInit();
        source.Freeze();
        return source;
    }

    private static byte[] Pixels(BitmapSource image)
    {
        var converted = new FormatConvertedBitmap(image, PixelFormats.Bgra32, null, 0);
        int stride = converted.PixelWidth * 4;
        var pixels = new byte[converted.PixelHeight * stride];
        converted.CopyPixels(pixels, stride, 0);
        return pixels;
    }

    // Same 12 x 12 centre crop as Android. Average covered pixels in RGBA
    // space so transparent fringes don't darken the fabric.
    internal static byte[] Fabric(BitmapSource image)
    {
        int w = image.PixelWidth, h = image.PixelHeight, side = Math.Min(w, h);
        var input = Pixels(image);
        var output = new byte[12 * 12 * 4];
        for (int j = 0; j < 12; j++)
        for (int i = 0; i < 12; i++)
        {
            int left = i * side / 12, top = j * side / 12;
            int right = Math.Max(left + 1, (i + 1) * side / 12), bottom = Math.Max(top + 1, (j + 1) * side / 12);
            long r = 0, g = 0, b = 0, a = 0;
            for (int y = top; y < bottom; y++)
            for (int x = left; x < right; x++)
            {
                int p = (((h - side) / 2 + y) * w + (w - side) / 2 + x) * 4;
                int alpha = input[p + 3];
                b += input[p] * alpha;
                g += input[p + 1] * alpha;
                r += input[p + 2] * alpha;
                a += alpha;
            }
            if (a == 0) continue;
            int at = (j * 12 + i) * 4;
            output[at] = (byte)(r / a);
            output[at + 1] = (byte)(g / a);
            output[at + 2] = (byte)(b / a);
            output[at + 3] = (byte)(a / ((right - left) * (bottom - top)));
        }
        return output;
    }

    private static string? QrText(BitmapSource image)
    {
        var reader = new BarcodeReaderGeneric {
            AutoRotate = true,
            Options = new ZXing.Common.DecodingOptions { TryHarder = true, PossibleFormats = new[] { BarcodeFormat.QR_CODE } }
        };
        return reader.Decode(Pixels(image), image.PixelWidth, image.PixelHeight,
            RGBLuminanceSource.BitmapFormat.BGRA32)?.Text;
    }

    internal static byte[] EncodeQr(string text)
    {
        if (text.Length is 0 or > 7089) throw new InvalidDataException("Code QR trop volumineux.");
        var writer = new QRCodeWriter();
        var hints = new Dictionary<EncodeHintType, object> { [EncodeHintType.MARGIN] = 4 };
        foreach (var level in new[] { ErrorCorrectionLevel.H, ErrorCorrectionLevel.Q, ErrorCorrectionLevel.M, ErrorCorrectionLevel.L })
        {
            if (level == ErrorCorrectionLevel.H && text.Length > 120 || level == ErrorCorrectionLevel.Q && text.Length > 465)
                continue;
            hints[EncodeHintType.ERROR_CORRECTION] = level;
            ZXing.Common.BitMatrix code;
            try { code = writer.encode(text, BarcodeFormat.QR_CODE, 1024, 1024, hints); }
            catch (WriterException) { continue; }
            var grayscale = new byte[code.Width * code.Height];
            for (int y = 0; y < code.Height; y++)
            for (int x = 0; x < code.Width; x++)
                grayscale[y * code.Width + x] = code[x, y] ? (byte)0 : (byte)255;
            var bitmap = BitmapSource.Create(code.Width, code.Height, 96, 96, PixelFormats.Gray8, null, grayscale, code.Width);
            if (QrText(bitmap) == text) return Png(bitmap);
        }
        throw new InvalidDataException("Code QR trop dense. Utilise le partage par fichier.");
    }

    private void MakeQr(JsonObject request)
    {
        var id = request.Text("id");
        string encoded = "";
        try { encoded = Convert.ToBase64String(EncodeQr(request.Text("text"))); }
        finally { Send("share.event.qr", $"{id}:{encoded}"); }
    }

    private void ReadQr(BitmapSource image)
    {
        var code = QrText(image) ?? throw new InvalidDataException("Aucun code QR lisible dans cette image.");
        string kind = code.Split(':', 2)[0] switch
        {
            "MP1" => "code", "ANIM1" => "extra_animation", "LOOK1" => "extra_look",
            _ => throw new InvalidDataException("Choisis un code QR Mii Plaza, de tenue ou d’animation.")
        };
        Send("share.event." + kind, code);
    }

    private FrameworkElement? DocumentImage(JsonObject data)
    {
        if (Figure(data.Text("book")) is BitmapSource figure)
            return new Image { Source = figure, Stretch = Stretch.Uniform, MaxHeight = 270, Margin = new Thickness(4) };
        if (data["base64"] == null) return null;
        var source = Decode(Convert.FromBase64String(data.Text("base64")), 2048);
        var image = new Image { Source = source, MaxHeight = 445, Stretch = Stretch.Uniform };
        AutomationProperties.SetName(image, data.Text("label"));
        if (data.Flag("qr")) RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        if (data.Text("type") != "console_capture") return image;
        return CropPanel(data, source);
    }

    private FrameworkElement CropPanel(JsonObject data, BitmapSource source)
    {
        int w = source.PixelWidth, h = source.PixelHeight;
        var canvas = new Canvas { Width = w, Height = h, Background = new ImageBrush(source), Cursor = Cursors.Cross };
        Rectangle Outline(Rect area, Brush color)
        {
            var border = new Rectangle { Width = area.Width, Height = area.Height, Stroke = color,
                StrokeThickness = Math.Max(1, w / 160d), IsHitTestVisible = false };
            Canvas.SetLeft(border, area.Left);
            Canvas.SetTop(border, area.Top);
            canvas.Children.Add(border);
            return border;
        }
        var crop = data["crop"]?.Deserialize<double[]>() ?? [0, 0, 1, 1];
        var region = new Rect(crop[0] * w, crop[1] * h, crop[2] * w, crop[3] * h);
        Outline(region, Brushes.DeepSkyBlue);
        int columns = Math.Max(1, data.Number("cols")), rows = Math.Max(1, data.Number("rows"));
        int candidate = data.Number("candidate", -1);
        double dx = region.Width / columns, dy = region.Height / rows;
        if (candidate >= 0)
            Outline(new Rect(region.Left + candidate % columns * dx,
                region.Top + candidate / columns * dy, dx, dy), Brushes.OrangeRed);
        Point start = default;
        Rectangle? pending = null;
        Point SafePoint(MouseEventArgs e)
        {
            var p = e.GetPosition(canvas);
            return new Point(Math.Clamp(p.X, 0, w), Math.Clamp(p.Y, 0, h));
        }
        canvas.MouseLeftButtonDown += (_, e) => { start = SafePoint(e); canvas.CaptureMouse(); };
        canvas.MouseMove += (_, e) =>
        {
            if (!canvas.IsMouseCaptured) return;
            if (pending != null) canvas.Children.Remove(pending);
            pending = Outline(new Rect(start, SafePoint(e)), Brushes.Yellow);
        };
        canvas.MouseLeftButtonUp += (_, e) =>
        {
            if (!canvas.IsMouseCaptured) return;
            canvas.ReleaseMouseCapture();
            if (pending != null) canvas.Children.Remove(pending);
            var area = new Rect(start, SafePoint(e));
            if (area.Width > w * .03 && area.Height > h * .03)
                Send("share.screen.crop", JsonSerializer.Serialize(new[] { area.X / w, area.Y / h, area.Width / w, area.Height / h }));
            else if (region.Contains(start))
            {
                int x = Math.Min(columns - 1, (int)((start.X - region.Left) / dx));
                int y = Math.Min(rows - 1, (int)((start.Y - region.Top) / dy));
                Send("share.screen.cell", (x + y * columns).ToString(CultureInfo.InvariantCulture));
            }
        };
        var body = new StackPanel();
        body.Children.Add(new Viewbox { Child = canvas, MaxHeight = 420, Stretch = Stretch.Uniform });
        body.Children.Add(LabelText("Fais glisser pour cadrer la zone. Clique sur une case pour la choisir.", 14, false, Tone("Muted")));
        var reset = new Button { Content = "Rétablir le cadrage", Margin = new Thickness(3, 5, 3, 0) };
        reset.Click += (_, _) => Send("share.screen.crop", "[0,0,1,1]");
        body.Children.Add(reset);
        return body;
    }
}
