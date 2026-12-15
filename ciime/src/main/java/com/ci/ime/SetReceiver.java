/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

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
