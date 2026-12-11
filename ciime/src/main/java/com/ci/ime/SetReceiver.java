package com.ci.ime;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** adb shell am broadcast -n com.ci.ime/.SetReceiver -a com.ci.ime.TEXT --es text "..." */
public class SetReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context context, Intent intent) {
        String t = intent.getStringExtra("text");
        if (t == null || CiIme.instance == null) return;
        CiIme.instance.setText(t);
    }
}
