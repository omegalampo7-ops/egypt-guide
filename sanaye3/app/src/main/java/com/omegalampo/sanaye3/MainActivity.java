/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omegalampo.sanaye3;

import android.app.Activity;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.InputType;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * صنايع: a customer describes a job and the request reaches a craftsman of that trade.
 *
 * Sign-in is anonymous: the app asks Supabase for an anonymous session on first launch and never asks
 * for an email, a code or a password. The session is a real Supabase user (role authenticated,
 * is_anonymous true), so the same row-level policies that protect the tables apply to it.
 */
public class MainActivity extends Activity {

  private static final String BASE = "https://fhtvvkfdbyezapimtfdk.supabase.co";
  private static final String ANON = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZodHZ2a2ZkYnllemFwaW10ZmRrIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY2OTczNzEsImV4cCI6MjExMjI3MzM3MX0.xuYlEyKz5Hd2O78MzLN2_p1qGXkn8_NZHjeMWnCrdCM";

  private static final String[] TRADES = {"سباك", "كهربائي", "نجار", "فني تكييف"};

  private final ExecutorService pool = Executors.newSingleThreadExecutor();
  private final Handler ui = new Handler(Looper.getMainLooper());
  private SharedPreferences prefs;
  private String token;
  private String uid;

  private LinearLayout root;

  @Override
  protected void onCreate(Bundle b) {
    super.onCreate(b);
    prefs = getSharedPreferences("sanaye3", MODE_PRIVATE);
    token = prefs.getString("token", null);
    uid = prefs.getString("uid", null);
    showStart();
    if (token == null) signIn();
  }

  // ---------- screens ----------

  private LinearLayout newRoot() {
    LinearLayout l = new LinearLayout(this);
    l.setOrientation(LinearLayout.VERTICAL);
    l.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
    l.setGravity(Gravity.TOP | Gravity.RIGHT);
    l.setPadding(dp(20), dp(28), dp(20), dp(20));
    l.setBackgroundColor(Color.parseColor("#0F1115"));
    setContentView(l);
    root = l;
    return l;
  }

  private TextView title(String s) {
    TextView t = new TextView(this);
    t.setText(s);
    t.setTextSize(26);
    t.setTypeface(Typeface.DEFAULT_BOLD);
    t.setTextColor(Color.parseColor("#F2C94C"));
    t.setGravity(Gravity.RIGHT);
    return t;
  }

  private TextView line(String s, int color) {
    TextView t = new TextView(this);
    t.setText(s);
    t.setTextSize(16);
    t.setTextColor(color);
    t.setGravity(Gravity.RIGHT);
    t.setPadding(0, dp(6), 0, dp(6));
    return t;
  }

  private Button button(String s, View.OnClickListener c) {
    Button b = new Button(this);
    b.setText(s);
    b.setAllCaps(false);
    b.setTextSize(17);
    b.setOnClickListener(c);
    LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, dp(56));
    p.topMargin = dp(10);
    b.setLayoutParams(p);
    return b;
  }

  private void showStart() {
    LinearLayout l = newRoot();
    l.addView(title("صنايع"));
    l.addView(line("اختار إنت مين", Color.parseColor("#C9CDD4")));
    l.addView(button("أنا زبون — عايز صنايعي", v -> showCustomer(null)));
    l.addView(button("أنا صنايعي — عايز طلبات", v -> showCraftsman(null)));
  }

  private void showCustomer(String trade) {
    LinearLayout l = newRoot();
    l.addView(title("صنايع"));
    l.addView(line("عايز صنايعي في إيه؟", Color.parseColor("#C9CDD4")));

    for (String t : TRADES) {
      Button b = button(t, v -> showCustomer(t));
      if (t.equals(trade)) b.setTypeface(Typeface.DEFAULT_BOLD);
      l.addView(b);
    }

    if (trade != null) {
      l.addView(line("الصنعة: " + trade, Color.parseColor("#F2C94C")));
      l.addView(line("وصف المشكلة", Color.parseColor("#C9CDD4")));
      EditText desc = new EditText(this);
      desc.setHint("مثال: حنفية في الحمام بتنقط");
      desc.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
      desc.setGravity(Gravity.RIGHT);
      l.addView(desc);
      l.addView(line("العنوان", Color.parseColor("#C9CDD4")));
      EditText addr = new EditText(this);
      addr.setHint("مثال: شارع الجمهورية، المحلة");
      addr.setGravity(Gravity.RIGHT);
      l.addView(addr);
      TextView out = line("", Color.parseColor("#C9CDD4"));
      l.addView(out);
      l.addView(button("ابعت الطلب", v -> {
        String d = desc.getText().toString().trim();
        String a = addr.getText().toString().trim();
        if (d.isEmpty() || a.isEmpty()) {
          out.setText("اكتب وصف المشكلة والعنوان الأول.");
          return;
        }
        out.setText("بيبعت…");
        send(trade, d, a, out, desc, addr);
      }));
    }
    l.addView(button("رجوع", v -> showStart()));
  }

  private void showCraftsman(String trade) {
    LinearLayout l = newRoot();
    l.addView(title("صنايع"));
    l.addView(line("إنت صنايعي في إيه؟", Color.parseColor("#C9CDD4")));

    for (String t : TRADES) {
      Button b = button(t, v -> {
        setTrade(t);
        showCraftsman(t);
      });
      if (t.equals(trade)) b.setTypeface(Typeface.DEFAULT_BOLD);
      l.addView(b);
    }

    if (trade != null) {
      l.addView(line("الطلبات في " + trade, Color.parseColor("#F2C94C")));
      LinearLayout list = new LinearLayout(this);
      list.setOrientation(LinearLayout.VERTICAL);
      ScrollView sc = new ScrollView(this);
      sc.addView(list);
      l.addView(sc, new LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
      TextView out = line("بيدوّر على الطلبات…", Color.parseColor("#C9CDD4"));
      l.addView(out);
      loadRequests(trade, list, out);
    }
    l.addView(button("رجوع", v -> showStart()));
  }

  // ---------- network ----------

  private void signIn() {
    pool.execute(() -> {
      try {
        String r = http("POST", BASE + "/auth/v1/signup", null, "{}", null);
        String[] parts = r.split("\n", 2);
        if (parts[0].startsWith("2")) {
          JSONObject o = new JSONObject(parts[1]);
          token = o.getString("access_token");
          uid = o.getJSONObject("user").getString("id");
          prefs.edit().putString("token", token).putString("uid", uid).apply();
        } else {
          fail("الدخول", parts[1]);
        }
      } catch (Exception e) {
        fail("الدخول", e.toString());
      }
    });
  }

  private void setTrade(String trade) {
    if (token == null || uid == null) {
      signIn();
      return;
    }
    pool.execute(() -> {
      try {
        JSONObject body = new JSONObject();
        body.put("id", uid);
        body.put("role", "craftsman");
        body.put("trade", trade);
        String r = http("POST", BASE + "/rest/v1/profiles?on_conflict=id", token,
            body.toString(), "resolution=merge-duplicates,return=minimal");
        if (!r.split("\n", 2)[0].startsWith("2")) fail("حفظ الصنعة", r);
      } catch (Exception e) {
        fail("حفظ الصنعة", e.toString());
      }
    });
  }

  private void send(String trade, String desc, String addr, TextView out,
                    EditText descField, EditText addrField) {
    if (token == null || uid == null) {
      out.setText("الدخول لسه بيتم، جرّب تاني بعد لحظة.");
      signIn();
      return;
    }
    pool.execute(() -> {
      try {
        JSONObject body = new JSONObject();
        body.put("customer_id", uid);
        body.put("trade", trade);
        body.put("description", desc);
        body.put("address", addr);
        String r = http("POST", BASE + "/rest/v1/requests", token, body.toString(),
            "return=representation");
        String[] parts = r.split("\n", 2);
        if (parts[0].startsWith("2")) {
          JSONArray arr = new JSONArray(parts[1]);
          String id = arr.length() > 0 ? arr.getJSONObject(0).optString("id") : "";
          // the form goes empty so the confirmation stands alone, not next to a filled form
          ui.post(() -> {
            descField.setText("");
            addrField.setText("");
            out.setText("تم إرسال الطلب — رقم " + id + "\nالصنايعية في " + trade + " هيشوفوه.");
          });
        } else {
          ui.post(() -> out.setText("مقدرتش أبعت: " + parts[1]));
        }
      } catch (Exception e) {
        ui.post(() -> out.setText("مقدرتش أبعت: " + e));
      }
    });
  }

  private void loadRequests(String trade, LinearLayout list, TextView out) {
    if (token == null || uid == null) {
      out.setText("الدخول لسه بيتم، جرّب تاني بعد لحظة.");
      signIn();
      return;
    }
    pool.execute(() -> {
      try {
        String url = BASE + "/rest/v1/requests?select=id,trade,description,address,status,created_at"
            + "&trade=eq." + enc(trade) + "&status=eq.new&order=created_at.desc&limit=20";
        String r = http("GET", url, token, null, null);
        String[] parts = r.split("\n", 2);
        if (!parts[0].startsWith("2")) {
          ui.post(() -> out.setText("مقدرتش أقرا الطلبات: " + parts[1]));
          return;
        }
        JSONArray arr = new JSONArray(parts[1]);
        ui.post(() -> {
          list.removeAllViews();
          if (arr.length() == 0) {
            out.setText("مفيش طلبات جديدة في " + trade + " دلوقتي.");
            return;
          }
          out.setText(arr.length() + " طلب في " + trade);
          for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.VERTICAL);
            card.setPadding(dp(10), dp(10), dp(10), dp(10));
            card.setBackgroundColor(Color.parseColor("#1A1E26"));
            LinearLayout.LayoutParams cp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            cp.topMargin = dp(8);
            card.setLayoutParams(cp);
            card.addView(line("المشكلة: " + o.optString("description"), Color.parseColor("#FFFFFF")));
            card.addView(line("العنوان: " + o.optString("address"), Color.parseColor("#C9CDD4")));
            final String rid = o.optString("id");
            card.addView(button("استلم الطلب", v -> take(rid, out, trade)));
            list.addView(card);
          }
        });
      } catch (Exception e) {
        ui.post(() -> out.setText("مقدرتش أقرا الطلبات: " + e));
      }
    });
  }

  private void take(String rid, TextView out, String trade) {
    pool.execute(() -> {
      try {
        String r = http("PATCH", BASE + "/rest/v1/requests?id=eq." + enc(rid), token,
            "{\"status\":\"taken\"}", "return=minimal");
        String code = r.split("\n", 2)[0];
        // a taken request must leave the list: showing it again would tell the next craftsman it is free
        ui.post(() -> {
          if (code.startsWith("2")) {
            Toast.makeText(this, "الطلب بقى معاك.", Toast.LENGTH_SHORT).show();
            showCraftsman(trade);
          } else {
            out.setText("مقدرتش: " + r);
          }
        });
      } catch (Exception e) {
        ui.post(() -> out.setText("مقدرتش: " + e));
      }
    });
  }

  /** One request: returns "<http code>\n<body>". Never throws for an HTTP error status. */
  private String http(String method, String url, String bearer, String body, String prefer)
      throws Exception {
    HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
    c.setRequestMethod(method);
    c.setRequestProperty("apikey", ANON);
    c.setRequestProperty("Authorization", "Bearer " + (bearer == null ? ANON : bearer));
    c.setRequestProperty("Content-Type", "application/json");
    if (prefer != null) c.setRequestProperty("Prefer", prefer);
    c.setConnectTimeout(20000);
    c.setReadTimeout(20000);
    if (body != null) {
      c.setDoOutput(true);
      OutputStream os = c.getOutputStream();
      os.write(body.getBytes(StandardCharsets.UTF_8));
      os.close();
    }
    int code = c.getResponseCode();
    InputStream is = code >= 400 ? c.getErrorStream() : c.getInputStream();
    StringBuilder sb = new StringBuilder();
    if (is != null) {
      BufferedReader br = new BufferedReader(new InputStreamReader(is, StandardCharsets.UTF_8));
      String l;
      while ((l = br.readLine()) != null) sb.append(l);
      br.close();
    }
    return code + "\n" + sb;
  }

  private void fail(String what, String detail) {
    ui.post(() -> Toast.makeText(this, what + ": " + detail, Toast.LENGTH_LONG).show());
  }

  private static String enc(String s) {
    try {
      return java.net.URLEncoder.encode(s, "UTF-8");
    } catch (Exception e) {
      return s;
    }
  }

  private int dp(int v) {
    return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v,
        getResources().getDisplayMetrics());
  }
}
