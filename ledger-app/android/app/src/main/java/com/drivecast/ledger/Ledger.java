package com.drivecast.ledger;

import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Locale;

/** The ledger page's summary (sent by sync/ledger-sync.js to the DriveCast server), read and kept here. */
final class Ledger {
    static final String BIN = "a87dadfb810dea0d6ca18a42";
    static final String URL_ = "https://studio.c-p.workers.dev/bin/" + BIN;
    /** the ledger page itself */
    static final String PAGE = "https://claude.ai/artifact/GxMZSPB3nD5R9scfwpNkdB";

    private Ledger() { }

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("ledger", Context.MODE_PRIVATE); }

    /** the last summary that came in ({} before the first sync) */
    static JSONObject data(Context c) {
        try { return new JSONObject(prefs(c).getString("json", "{}")); } catch (Exception e) { return new JSONObject(); }
    }

    static boolean empty(JSONObject o) {
        return o.optJSONObject("today") == null && o.optJSONObject("daily") == null && o.optJSONObject("cycle") == null
                && (o.optJSONArray("categories") == null || o.optJSONArray("categories").length() == 0);
    }

    /** Fetch the summary (on a worker thread), keep it, redraw the widgets. */
    static void refresh(Context ctx, Runnable done) {
        final Context app = ctx.getApplicationContext();
        new Thread(() -> {
            try {
                HttpURLConnection c = (HttpURLConnection) new URL(URL_ + "?t=" + System.currentTimeMillis()).openConnection();
                c.setConnectTimeout(15_000);
                c.setReadTimeout(20_000);
                c.setUseCaches(false);
                if (c.getResponseCode() == 200) {
                    StringBuilder sb = new StringBuilder();
                    try (BufferedReader r = new BufferedReader(new InputStreamReader(c.getInputStream(), "UTF-8"))) {
                        String line;
                        while ((line = r.readLine()) != null) sb.append(line);
                    }
                    JSONObject o = new JSONObject(sb.toString());
                    prefs(app).edit().putString("json", o.toString()).putLong("fetchedAt", System.currentTimeMillis()).apply();
                }
            } catch (Exception ignored) {
            }
            LedgerWidgets.drawAll(app);
            if (done != null) done.run();
        }).start();
    }

    static String money(double v) { return String.format(Locale.US, "%,.2f", v); }

    static String money(JSONObject o, String k) { return o != null && o.has(k) ? money(o.optDouble(k)) : "—"; }

    static String ago(JSONObject o) {
        long t = o.optLong("updatedAt", 0);
        if (t <= 0) return "";
        long m = (System.currentTimeMillis() - t) / 60_000L;
        if (m < 1) return "الآن";
        if (m < 60) return "قبل " + m + " د";
        if (m < 1440) return "قبل " + (m / 60) + " س";
        return "قبل " + (m / 1440) + " يوم";
    }

    static int[] ids(Context c, Class<?> cls) {
        try { return AppWidgetManager.getInstance(c).getAppWidgetIds(new ComponentName(c, cls)); } catch (Exception e) { return new int[0]; }
    }

    static JSONArray categories(JSONObject o) {
        JSONArray a = o.optJSONArray("categories");
        return a != null ? a : new JSONArray();
    }
}
