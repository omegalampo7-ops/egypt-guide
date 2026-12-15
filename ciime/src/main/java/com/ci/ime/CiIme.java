/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.ci.ime;

import android.inputmethodservice.InputMethodService;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;

/** No keyboard on screen: it only commits the text a broadcast gives it into the focused field. */
public class CiIme extends InputMethodService {
    static CiIme instance;
    private String pending;

    @Override public void onCreate() {
        super.onCreate();
        instance = this;
    }

    @Override public void onDestroy() {
        if (instance == this) instance = null;
        super.onDestroy();
    }

    @Override public View onCreateInputView() {
        return new View(this);
    }

    @Override public void onStartInput(EditorInfo info, boolean restarting) {
        super.onStartInput(info, restarting);
        flush();
    }

    @Override public void onStartInputView(EditorInfo info, boolean restarting) {
        super.onStartInputView(info, restarting);
        flush();
    }

    void setText(String t) {
        pending = t;
        flush();
    }

    private void flush() {
        if (pending == null) return;
        InputConnection ic = getCurrentInputConnection();
        if (ic == null) return;
        ic.commitText(pending, 1);
        pending = null;
    }
}
