package com.drivecast.ledger;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import org.json.JSONArray;
import org.json.JSONObject;

/** The app: the summary as text, a refresh, the ledger page, and how to add the widgets. */
public class MainActivity extends Activity {
    private LinearLayout list;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView s = new ScrollView(this);
        s.setBackgroundColor(Color.parseColor("#0A0D12"));
        list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        int p = dp(18);
        list.setPadding(p, p * 2, p, p);
        s.addView(list);
        setContentView(s);
        show();
    }

    @Override protected void onResume() {
        super.onResume();
        Ledger.refresh(this, () -> runOnUiThread(this::show));
    }

    private void show() {
        list.removeAllViews();
        JSONObject o = Ledger.data(this);
        text("دفتر الحساب", 26, Color.WHITE, true);
        text(Ledger.empty(o) ? "لم يُرسل الدفتر بياناته بعد: افتح الدفتر وأضف إليه المزامنة (ledger-sync.js)." : "آخر مزامنة " + Ledger.ago(o), 13, Color.GRAY, false);
        if (!Ledger.empty(o)) {
            JSONObject t = o.optJSONObject("today"), d = o.optJSONObject("daily"), y = o.optJSONObject("cycle");
            String cur = " " + o.optString("currency", "ر.ع");
            if (t != null) block("رصيد اليوم", Ledger.money(t, "to") + cur, "من " + Ledger.money(t, "from") + " · صرفت " + Ledger.money(t, "spent"));
            if (d != null) block("ميزانية اليوم", Ledger.money(d, "today") + cur, "الطبيعية " + Ledger.money(d, "normal") + " · متبقٍ " + d.optInt("daysLeft") + " أيام");
            if (y != null) block("نهاية الدورة", Ledger.money(y, "endBalance") + cur, "بعد الراتب " + Ledger.money(y, "afterSalary"));
            JSONArray a = Ledger.categories(o);
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < Math.min(8, a.length()); i++) {
                JSONObject x = a.optJSONObject(i);
                if (x != null) sb.append(x.optString("name")).append("  ").append(Ledger.money(x.optDouble("amount"))).append('\n');
            }
            if (sb.length() > 0) block("الصرف حسب الفئة", Ledger.money(o, "total") + cur, sb.toString().trim());
        }
        button("⟳ تحديث", v -> Ledger.refresh(this, () -> runOnUiThread(this::show)));
        button("افتح الدفتر", v -> startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(Ledger.PAGE))));
        text("لإضافة الودجات: اضغط مطوّلاً على الشاشة الرئيسية ← الودجات ← دفتر الحساب", 13, Color.GRAY, false);
    }

    private void block(String k, String big, String sub) {
        LinearLayout c = new LinearLayout(this);
        c.setOrientation(LinearLayout.VERTICAL);
        c.setPadding(dp(16), dp(14), dp(16), dp(14));
        GradientDrawable g = new GradientDrawable();
        g.setColor(Color.parseColor("#1AFFFFFF"));
        g.setCornerRadius(dp(18));
        c.setBackground(g);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.topMargin = dp(12);
        list.addView(c, lp);
        c.addView(label(k, 13, Color.parseColor("#FAC74D"), true));
        c.addView(label(big, 28, Color.WHITE, true));
        c.addView(label(sub, 13, Color.LTGRAY, false));
    }

    private void text(String s, int sp, int color, boolean bold) {
        TextView t = label(s, sp, color, bold);
        t.setPadding(0, dp(8), 0, dp(8));
        list.addView(t);
    }

    private TextView label(String s, int sp, int color, boolean bold) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(sp);
        t.setTextColor(color);
        t.setGravity(Gravity.START);
        if (bold) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    private void button(String s, View.OnClickListener l) {
        Button b = new Button(this);
        b.setText(s);
        b.setOnClickListener(l);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.topMargin = dp(12);
        list.addView(b, lp);
    }

    private int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }
}
