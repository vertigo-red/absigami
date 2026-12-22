package org.absigami.app;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.pdf.PdfRenderer;
import android.os.ParcelFileDescriptor;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

public final class AndroidBridge {
    private static final String ALIAS = "absigami.login";

    private static SecretKey key() throws Exception {
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        if (store.containsAlias(ALIAS))
            return (SecretKey) store.getKey(ALIAS, null);
        KeyGenerator generator = KeyGenerator.getInstance("AES", "AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder(ALIAS,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return generator.generateKey();
    }

    public static boolean save(Context context, String json) {
        android.content.SharedPreferences prefs = context.getSharedPreferences("login", 0);
        if (json.isEmpty()) return prefs.edit().clear().commit();
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, key());
            byte[] data = cipher.doFinal(json.getBytes(StandardCharsets.UTF_8));
            return prefs.edit().putString("iv", Base64.encodeToString(cipher.getIV(), Base64.NO_WRAP))
                    .putString("data", Base64.encodeToString(data, Base64.NO_WRAP)).commit();
        } catch (Exception e) {
            prefs.edit().clear().apply();
            return false;
        }
    }

    public static String load(Context context) {
        android.content.SharedPreferences prefs = context.getSharedPreferences("login", 0);
        if (!prefs.contains("data")) return "";
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            byte[] iv = Base64.decode(prefs.getString("iv", ""), Base64.DEFAULT);
            cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, iv));
            byte[] data = Base64.decode(prefs.getString("data", ""), Base64.DEFAULT);
            return new String(cipher.doFinal(data), StandardCharsets.UTF_8);
        } catch (Exception e) {
            return "";
        }
    }

    private PdfRenderer renderer;

    public int open(String path) {
        close();
        if (path.isEmpty()) return 0;
        try {
            ParcelFileDescriptor fd = ParcelFileDescriptor.open(new File(path), ParcelFileDescriptor.MODE_READ_ONLY);
            try {
                renderer = new PdfRenderer(fd);
            } catch (Exception e) {
                fd.close();
                return 0;
            }
            return renderer.getPageCount();
        } catch (Exception e) {
            return 0;
        }
    }

    public void close() {
        if (renderer != null) renderer.close();
        renderer = null;
    }

    public int[] render(int index, int width, int height) {
        try (PdfRenderer.Page page = renderer.openPage(index)) {
            float scale = Math.min((float) width / page.getWidth(), (float) height / page.getHeight());
            int w = Math.max(1, Math.round(page.getWidth() * scale));
            int h = Math.max(1, Math.round(page.getHeight() * scale));
            Bitmap bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
            bitmap.eraseColor(Color.WHITE);
            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
            int[] pixels = new int[w * h + 2];
            pixels[0] = w;
            pixels[1] = h;
            bitmap.getPixels(pixels, 2, w, 0, 0, w, h);
            bitmap.recycle();
            return pixels;
        } catch (RuntimeException e) {
            return null;
        }
    }
}
