/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import org.json.JSONObject
import java.io.File

class Templates(private val ctx: Context) {
    class Tpl(val name: String, val bmp: Bitmap, val screenWidth: Int, val screenHeight: Int)

    private val dir = File(ctx.filesDir, "templates").apply { mkdirs() }
    private val meta = File(dir, "meta.json")

    fun names(): List<String> = dir.listFiles { f -> f.name.endsWith(".png") }?.map { it.name.removeSuffix(".png") }?.sorted() ?: emptyList()
    fun has(name: String): Boolean = File(dir, "$name.png").exists()
    fun calibrated(): Boolean = names().isNotEmpty() && meta.exists()

    /** A template learned automatically starts unconfirmed; only a person can confirm it. */
    fun save(name: String, bmp: Bitmap, screenWidth: Int, screenHeight: Int, confirmed: Boolean = true, atX: Int = -1, atY: Int = -1) {
        File(dir, "$name.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        val j = if (meta.exists()) JSONObject(meta.readText()) else JSONObject()
        j.put(name, JSONObject().put("w", screenWidth).put("h", screenHeight).put("confirmed", confirmed)
            .put("atX", atX).put("atY", atY))
        meta.writeText(j.toString())
    }

    fun load(name: String): Tpl? {
        val f = File(dir, "$name.png")
        if (!f.exists()) return null
        val bmp = BitmapFactory.decodeFile(f.absolutePath) ?: return null
        val j = if (meta.exists()) JSONObject(meta.readText()) else JSONObject()
        val m = j.optJSONObject(name)
        return Tpl(name, bmp, m?.optInt("w", bmp.width) ?: bmp.width, m?.optInt("h", bmp.height) ?: bmp.height)
    }

    /**
     * True when this template may arm a tap. Templates written before the flag existed were
     * calibrated by hand in the panel, so a missing flag counts as confirmed; only a template that
     * learning mode wrote with confirmed=false is inert.
     */
    fun isConfirmed(name: String): Boolean {
        if (!meta.exists()) return false
        return try { JSONObject(meta.readText()).optJSONObject(name)?.optBoolean("confirmed", true) ?: false }
        catch (e: Exception) { false }
    }

    fun confirm(name: String) {
        if (!meta.exists()) return
        try {
            val j = JSONObject(meta.readText())
            val m = j.optJSONObject(name) ?: return
            m.put("confirmed", true)
            j.put(name, m)
            meta.writeText(j.toString())
        } catch (e: Exception) { }
    }

    /** Where on the screen this template was learned, or null for a template saved before positions were kept. */
    fun position(name: String): Pair<Int, Int>? {
        if (!meta.exists()) return null
        return try {
            val m = JSONObject(meta.readText()).optJSONObject(name) ?: return null
            val x = m.optInt("atX", -1); val y = m.optInt("atY", -1)
            if (x < 0 || y < 0) null else x to y
        } catch (e: Exception) { null }
    }

    fun all(): List<Tpl> = names().mapNotNull { load(it) }
    fun clear() { dir.listFiles()?.forEach { it.delete() } }
}
