/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/** All positions are percent of the full screen (x%, y%), measured on Omega's 576x1280 video (= 9:20, same as 1080x2400). */
object P {
    val ENTER = 50.0 to 71.2          // S1 enter button
    val RANKING_ICON = 34.7 to 93.0   // S1 ranking list icon (alternative way to S2)
    val CHALLENGE = 15.0 to 22.0      // S2 green challenge button
    val HERO = 87.0 to 15.0           // S3 4th hero card (the selected one in the video)
    val HERO_OK = 49.0 to 97.0        // S3 OK button
    val CONFIRM = 50.0 to 66.3        // S6 victory confirm
    // S5 play area (animals only appear here)
    const val PLAY_X0 = 0.0; const val PLAY_X1 = 100.0
    const val PLAY_Y0 = 30.0; const val PLAY_Y1 = 78.0
    // never tap here: quit X in S5
    val QUIT_X = 91.0 to 7.2
    const val PKG = "and.onemt.war.ar"
}
