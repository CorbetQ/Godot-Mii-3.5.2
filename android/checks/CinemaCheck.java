package fr.corbetq.plaza.checks;

import android.graphics.Bitmap;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.os.Looper;
import java.io.File;
import java.util.Base64;
import org.json.JSONObject;

/**
 * Device-only check. Runs outside the application, using the installed APK's
 * actual recording, AAC, AVC and interleaving code. No user media or permissions.
 */
public final class CinemaCheck {
    private static void verify(boolean valid, String message) {
        if (!valid) throw new AssertionError(message);
    }

    private static byte[] audio() throws Exception {
        byte[] raw = new byte[44100 * 2];
        for (int i = 0; i < 44100; i++) {
            int value = i < 5880 ? 0 : (int)(12500 * Math.sin(i * 2 * Math.PI * 440 / 44100));
            raw[i * 2] = (byte)value;
            raw[i * 2 + 1] = (byte)(value >> 8);
        }
        Class<?> type = Class.forName("fr.corbetq.plaza.FilmSound");
        Object sound = type.getConstructor().newInstance();
        JSONObject meta = new JSONObject((String)type.getMethod("importPcm", String.class, boolean.class)
                .invoke(sound, Base64.getEncoder().encodeToString(raw), true));
        verify(meta.getJSONArray("levels").length() == 15, "expected 15 mouth frames");
        verify(meta.getJSONArray("levels").getInt(0) == 0 &&
                meta.getJSONArray("levels").getInt(4) > 40, "speech envelope missing");
        meta.put("duration", 1).put("gain", 80);
        byte[] pcm = (byte[])type.getMethod("pcm", JSONObject.class).invoke(sound, meta);
        verify(pcm.length == raw.length, "invalid monitor duration");
        type.getMethod("clear").invoke(sound);
        verify(((byte[])type.getMethod("pcm", JSONObject.class).invoke(sound, meta)).length == 0,
                "recording not released");
        return pcm;
    }

    private static void checkMovie(File target, byte[] pcm) throws Exception {
        Class<?> type = Class.forName("fr.corbetq.plaza.Movie");
        Bitmap bitmap = Bitmap.createBitmap(480, 480, Bitmap.Config.ARGB_8888);
        try (AutoCloseable movie = (AutoCloseable)type.getConstructor(File.class, int.class, byte[].class)
                 .newInstance(target, 1, pcm)) {
            for (int i = 0; i < 15; i++) {
                bitmap.eraseColor(0xffe02832 + (i << 8));
                type.getMethod("append", int.class, Bitmap.class, boolean.class).invoke(movie, i, bitmap, i == 14);
            }
        } finally {
            bitmap.recycle();
        }
        MediaExtractor extractor = new MediaExtractor();
        try {
            extractor.setDataSource(target.getPath());
            int count = pcm.length > 0 ? 2 : 1;
            verify(extractor.getTrackCount() == count, "incorrect track count");
            boolean video = false;
            boolean audio = false;
            int frames = 0, packets = 0;
            long lastAudio = -1, lastVideo = -1;
            int videoIndex = -1;
            for (int i = 0; i < count; i++) {
                MediaFormat format = extractor.getTrackFormat(i);
                String mime = format.getString(MediaFormat.KEY_MIME);
                if ("video/avc".equals(mime)) {
                    video = true;
                    videoIndex = i;
                }
                if ("audio/mp4a-latm".equals(mime)) {
                    audio = true;
                    verify(format.getInteger(MediaFormat.KEY_SAMPLE_RATE) == 44100, "AAC sample rate");
                    verify(format.getInteger(MediaFormat.KEY_CHANNEL_COUNT) == 1, "AAC channels");
                }
                extractor.selectTrack(i);
            }
            verify(video && audio == (count == 2), "unexpected MP4 track type");
            while (extractor.getSampleTrackIndex() >= 0) {
                long time = extractor.getSampleTime();
                if (extractor.getSampleTrackIndex() == videoIndex) {
                    verify(time > lastVideo, "video timestamps");
                    lastVideo = time;
                    frames++;
                } else {
                    verify(time > lastAudio, "AAC timestamps");
                    lastAudio = time;
                    packets++;
                }
                if (!extractor.advance()) break;
            }
            verify(frames == 15 && Math.abs(lastVideo - 933333) < 4000, "missing video frames");
            if (audio) verify(packets >= 41 && Math.abs(lastVideo-lastAudio) < 75000, "AAC/video drift");
            System.out.println("AVC frames=" + frames + " AAC packets=" + packets
                    + " audioUs=" + lastAudio + " videoUs=" + lastVideo);
        } finally {
            extractor.release();
        }
    }

    public static void main(String[] args) throws Exception {
        if (Looper.getMainLooper() == null) Looper.prepareMainLooper();
        File clip = new File(args[0]);
        try {
            checkMovie(clip, audio());
            checkMovie(clip, new byte[0]);
            System.out.println("CINEMA_OK");
        } finally {
            clip.delete();
        }
    }
}
