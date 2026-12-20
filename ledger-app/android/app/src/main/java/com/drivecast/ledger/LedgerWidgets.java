package com.drivecast.ledger;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/** The four home-screen widgets: today's balance, the daily budget, the end of the cycle, spending by category. */
public final class LedgerWidgets {
    private LedgerWidgets() { }

    static final int GREEN = Color.parseColor("#33D399"), RED = Color.parseColor("#F75C5C"), GOLD = Color.parseColor("#FAC74D"), WHITE = Color.WHITE;

    public static class Base extends AppWidgetProvider {
        @Override public void onUpdate(Context c, AppWidgetManager m, int[] ids) {
            drawAll(c);              // what is kept, at once
            Ledger.refresh(c, null); // then the fresh summary
        }
    }

    public static class Today extends Base { }
    public static class Daily extends Base { }
    public static class Cycle extends Base { }
    public static class Categories extends Base { }

    /** ⟳ on a widget */
    public static class Refresh extends BroadcastReceiver {
        @Override public void onReceive(Context c, Intent i) {
            final PendingResult r = goAsync();
            Ledger.refresh(c, r::finish);
        }
    }

    static void drawAll(Context c) {
        AppWidgetManager m = AppWidgetManager.getInstance(c);
        JSONObject o = Ledger.data(c);
        for (int id : Ledger.ids(c, Today.class)) safe(m, id, today(c, o));
        for (int id : Ledger.ids(c, Daily.class)) safe(m, id, daily(c, o));
        for (int id : Ledger.ids(c, Cycle.class)) safe(m, id, cycle(c, o));
        for (int id : Ledger.ids(c, Categories.class)) safe(m, id, categories(c, o));
    }

    private static void safe(AppWidgetManager m, int id, RemoteViews v) {
        try { m.updateAppWidget(id, v); } catch (Exception ignored) { }
    }

    /** the card layout with its header, taps and the empty state */
    private static RemoteViews card(Context c, JSONObject o, int layout, String title) {
        RemoteViews v = new RemoteViews(c.getPackageName(), layout);
        v.setTextViewText(R.id.title, title);
        v.setTextViewText(R.id.updated, Ledger.ago(o));
        v.setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(c, 1,
                new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT));
        v.setOnClickPendingIntent(R.id.refresh, PendingIntent.getBroadcast(c, 2,
                new Intent(c, Refresh.class), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT));
        boolean empty = Ledger.empty(o);
        v.setViewVisibility(R.id.empty, empty ? View.VISIBLE : View.GONE);
        if (layout == R.layout.w_card) {
            v.setViewVisibility(R.id.body, empty ? View.GONE : View.VISIBLE);
            v.setViewVisibility(R.id.badge, empty ? View.GONE : View.VISIBLE);
            v.setViewVisibility(R.id.foot, empty ? View.GONE : View.VISIBLE);
        }
        return v;
    }

    private static RemoteViews today(Context c, JSONObject o) {
        JSONObject t = o.optJSONObject("today");
        RemoteViews v = card(c, o, R.layout.w_card, "رصيد اليوم" + (t != null && !t.optString("label").isEmpty() ? " · " + t.optString("label") : ""));
        if (t == null) return v;
        v.setTextViewText(R.id.label, "من " + Ledger.money(t, "from"));
        v.setTextViewText(R.id.big, Ledger.money(t, "to"));
        v.setTextViewText(R.id.line, t.has("spent") ? "صرفت اليوم " + Ledger.money(t, "spent") + " " + o.optString("currency", "ر.ع") : "");
        if (t.has("vsPlan")) {
            double d = t.optDouble("vsPlan");
            v.setTextViewText(R.id.badge, (d < 0 ? "أقل من الخطة " : "أعلى من الخطة ") + Ledger.money(Math.abs(d)));
            v.setTextColor(R.id.badge, d < 0 ? RED : GREEN);
        } else v.setViewVisibility(R.id.badge, View.GONE);
        v.setTextViewText(R.id.foot, t.has("plan") ? "الخطة تقول " + Ledger.money(t, "plan") : "");
        return v;
    }

    private static RemoteViews daily(Context c, JSONObject o) {
        JSONObject d = o.optJSONObject("daily");
        RemoteViews v = card(c, o, R.layout.w_card, "الميزانية اليومية");
        if (d == null) return v;
        v.setTextViewText(R.id.label, "ميزانية اليوم");
        v.setTextViewText(R.id.big, Ledger.money(d, "today") + " " + o.optString("currency", "ر.ع"));
        boolean below = d.has("today") && d.has("normal") && d.optDouble("today") < d.optDouble("normal");
        v.setTextColor(R.id.big, below ? GOLD : GREEN);
        v.setTextViewText(R.id.line, "الطبيعية " + Ledger.money(d, "normal") + " يومياً");
        v.setTextViewText(R.id.badge, d.has("daysLeft") ? "متبقٍ " + d.optInt("daysLeft") + " أيام" : "");
        v.setTextColor(R.id.badge, WHITE);
        String foot = d.optString("until").isEmpty() ? "" : "حتى " + d.optString("until");
        if (d.has("target")) foot += (foot.isEmpty() ? "" : " · ") + "الهدف " + Ledger.money(d, "target");
        v.setTextViewText(R.id.foot, foot);
        return v;
    }

    private static RemoteViews cycle(Context c, JSONObject o) {
        JSONObject y = o.optJSONObject("cycle");
        RemoteViews v = card(c, o, R.layout.w_card, "نهاية الدورة");
        if (y == null) return v;
        v.setTextViewText(R.id.label, "الرصيد بنهاية " + (y.optString("endLabel").isEmpty() ? "الدورة" : y.optString("endLabel")));
        v.setTextViewText(R.id.big, Ledger.money(y, "endBalance"));
        if (y.has("planEnd") && y.has("endBalance")) {
            double diff = y.optDouble("endBalance") - y.optDouble("planEnd");
            v.setTextViewText(R.id.line, (diff < 0 ? "أقل من الخطة بـ " : "أعلى من الخطة بـ ") + Ledger.money(Math.abs(diff)) + " · الخطة " + Ledger.money(y, "planEnd"));
            v.setTextColor(R.id.line, diff < 0 ? RED : GREEN);
        } else v.setTextViewText(R.id.line, "");
        v.setTextViewText(R.id.badge, "بعد الراتب " + Ledger.money(y, "afterSalary"));
        v.setTextColor(R.id.badge, GREEN);
        v.setInt(R.id.badge, "setBackgroundResource", R.drawable.pill_green);
        v.setTextViewText(R.id.foot, y.has("salary") ? "+ الراتب " + Ledger.money(y, "salary") : "");
        return v;
    }

    private static final int[] ROWS = {R.id.row0, R.id.row1, R.id.row2, R.id.row3, R.id.row4, R.id.row5, R.id.row6, R.id.row7};
    private static final int[] NAMES = {R.id.name0, R.id.name1, R.id.name2, R.id.name3, R.id.name4, R.id.name5, R.id.name6, R.id.name7};
    private static final int[] BARS = {R.id.bar0, R.id.bar1, R.id.bar2, R.id.bar3, R.id.bar4, R.id.bar5, R.id.bar6, R.id.bar7};
    private static final int[] AMOUNTS = {R.id.amount0, R.id.amount1, R.id.amount2, R.id.amount3, R.id.amount4, R.id.amount5, R.id.amount6, R.id.amount7};

    private static RemoteViews categories(Context c, JSONObject o) {
        RemoteViews v = card(c, o, R.layout.w_categories, "الصرف حسب الفئة");
        JSONArray a = Ledger.categories(o);
        List<JSONObject> list = new ArrayList<>();
        for (int i = 0; i < a.length(); i++) if (a.optJSONObject(i) != null) list.add(a.optJSONObject(i));
        Collections.sort(list, (x, y) -> Double.compare(y.optDouble("amount"), x.optDouble("amount")));
        double top = list.isEmpty() ? 1 : Math.max(0.01, list.get(0).optDouble("amount"));
        for (int i = 0; i < ROWS.length; i++) {
            if (i >= list.size()) { v.setViewVisibility(ROWS[i], View.GONE); continue; }
            JSONObject x = list.get(i);
            v.setViewVisibility(ROWS[i], View.VISIBLE);
            v.setTextViewText(NAMES[i], x.optString("name"));
            v.setTextViewText(AMOUNTS[i], Ledger.money(x.optDouble("amount")));
            v.setProgressBar(BARS[i], 1000, (int) Math.max(20, Math.round(1000 * x.optDouble("amount") / top)), false);
        }
        String foot = o.has("total") ? "المجموع " + Ledger.money(o, "total") + " " + o.optString("currency", "ر.ع") : "";
        if (o.has("count")) foot += " · " + o.optInt("count") + " عملية";
        v.setTextViewText(R.id.foot, foot);
        v.setViewVisibility(R.id.foot, list.isEmpty() ? View.GONE : View.VISIBLE);
        return v;
    }
}
