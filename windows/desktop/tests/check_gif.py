"""Run with Python 3, Pillow and .NET 8. No Windows UI or movie assets needed."""

import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile

from PIL import Image

PROJECT = """<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <OutputType>Exe</OutputType>
  </PropertyGroup>
</Project>"""

# The first frames check channel order. Noise forces repeated LZW dictionary
# resets; the final frames exercise long runs, delays and the duration limit.
PROBE = r"""
using System;
using System.IO;
using System.Security.Cryptography;
using MiiPlaza;

static void Reject<T>(Action action) where T : Exception
{
    try { action(); }
    catch (T) { return; }
    throw new Exception("Invalid input accepted.");
}

int n = GifWriter.Side * GifWriter.Side;
var pixels = new byte[n * 4];
var rgb = new byte[n * 3];
var rng = new Random(8);
using var file = File.Create("movie.gif");
using var hashes = File.CreateText("pixel-hashes.txt");
var writer = new GifWriter(file);
Reject<InvalidOperationException>(() => writer.Finish());
Reject<ArgumentException>(() => writer.Frame(new byte[4]));
for (int i = 0; i < 180; i++)
{
    if (i >= 3 && i < 8) rng.NextBytes(pixels);
    for (int j = 0; j < n; j++)
    {
        if (i < 3 || i >= 8)
        {
            pixels[4*j] = (byte)(i == 2 ? 255 : 0);
            pixels[4*j+1] = (byte)(i == 1 ? 255 : 0);
            pixels[4*j+2] = (byte)(i == 0 ? 255 : i >= 8 ? i : 0);
        }
        pixels[4*j+3] = 255;
        rgb[3*j] = (byte)(pixels[4*j+2] / 32 * 255 / 7);
        rgb[3*j+1] = (byte)(pixels[4*j+1] / 32 * 255 / 7);
        rgb[3*j+2] = (byte)(pixels[4*j] / 64 * 85);
    }
    hashes.WriteLine(Convert.ToHexString(SHA256.HashData(rgb)));
    writer.Frame(pixels);
}
Reject<InvalidOperationException>(() => writer.Frame(pixels));
writer.Finish();
Reject<InvalidOperationException>(() => writer.Finish());
"""


def main():
    with tempfile.TemporaryDirectory() as name:
        work = Path(name)
        (work / "Check.csproj").write_text(PROJECT)
        (work / "Probe.cs").write_text(PROBE)
        shutil.copy(Path(__file__).resolve().parents[1] / "GifWriter.cs", work)
        subprocess.run(["dotnet", "run", "-c", "Release"], cwd=work, check=True)
        hashes = (work / "pixel-hashes.txt").read_text().splitlines()
        with Image.open(work / "movie.gif") as image:
            assert image.format == "GIF"
            assert image.size == (320, 320)
            assert image.info["loop"] == 0
            assert image.n_frames == len(hashes) == 180
            duration = 0
            for i, expected in enumerate(hashes):
                image.seek(i)
                assert image.info["duration"] == [70, 60, 70][i % 3]
                duration += image.info["duration"]
                pixels = image.convert("RGB").tobytes()
                assert hashlib.sha256(pixels).hexdigest().upper() == expected, i
            assert duration == 12000
    print("GIF89a OK • 180 frames • 320 × 320 • 15 fps • 12 s • loop")


if __name__ == "__main__":
    main()
