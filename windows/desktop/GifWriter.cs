using System;
using System.Collections.Generic;
using System.IO;

namespace MiiPlaza;

// Streaming counterpart of Android's GifWriter.kt. One fixed palette avoids
// flicker at shot boundaries. LZW never buffers a completed frame.
internal sealed class GifWriter
{
    internal const int Side = 320, Fps = 15, Limit = 12 * Fps;
    private readonly Stream output;
    private readonly Dictionary<int, int> codes = new(4096);
    private readonly byte[] block = new byte[255];
    private int frames;
    private bool finished;

    internal GifWriter(Stream destination)
    {
        output = destination;
        output.Write("GIF89a"u8);
        Word(Side);
        Word(Side);
        output.Write([247, 0, 0]);
        for (int i = 0; i < 256; i++)
        {
            output.WriteByte((byte)((i >> 5) * 255 / 7));
            output.WriteByte((byte)(((i >> 2) & 7) * 255 / 7));
            output.WriteByte((byte)((i & 3) * 85));
        }
        output.Write([33, 255, 11]);
        output.Write("NETSCAPE2.0"u8);
        output.Write([3, 1, 0, 0, 0]); // continuous loop
    }

    private void Word(int v)
    {
        output.WriteByte((byte)v);
        output.WriteByte((byte)(v >> 8));
    }

    internal void Frame(ReadOnlySpan<byte> bgra)
    {
        if (finished || frames >= Limit) throw new InvalidOperationException("Film terminé.");
        if (bgra.Length != Side * Side * 4) throw new ArgumentException("Dimensions incorrectes.", nameof(bgra));
        output.Write([33, 249, 4, 4]);
        Word(frames % 3 == 1 ? 6 : 7); // 7 + 6 + 7 centiseconds per three frames
        output.Write([0, 0, 44]);
        Word(0);
        Word(0);
        Word(Side);
        Word(Side);
        output.Write([0, 8]);
        int count = 0, pending = 0, bits = 0, width = 9, next = 258;
        void Flush()
        {
            if (count == 0) return;
            output.WriteByte((byte)count);
            output.Write(block, 0, count);
            count = 0;
        }
        void Emit(int code)
        {
            pending |= code << bits;
            bits += width;
            while (bits >= 8)
            {
                block[count++] = (byte)pending;
                if (count == block.Length) Flush();
                pending >>= 8;
                bits -= 8;
            }
            // The decoder learns each new dictionary entry one code later.
            if (next == (1 << width) && width < 12) width++;
        }

        codes.Clear();
        Emit(256);
        int prefix = -1;
        for (int i = 0; i < bgra.Length; i += 4)
        {
            int value = (bgra[i + 2] & 224) | ((bgra[i + 1] >> 3) & 28) | (bgra[i] >> 6);
            if (prefix == -1) { prefix = value; continue; }
            int key = (prefix << 8) | value;
            if (codes.TryGetValue(key, out int sequence)) { prefix = sequence; continue; }
            Emit(prefix);
            if (next < 4096) codes[key] = next++;
            else
            {
                Emit(256);
                width = 9;
                next = 258;
                codes.Clear();
            }
            prefix = value;
        }
        Emit(prefix);
        Emit(257);
        if (bits > 0) block[count++] = (byte)pending;
        Flush();
        output.WriteByte(0);
        frames++;
    }

    internal void Finish()
    {
        if (finished || frames == 0) throw new InvalidOperationException("Film vide ou déjà terminé.");
        output.WriteByte(59);
        finished = true;
    }
}
