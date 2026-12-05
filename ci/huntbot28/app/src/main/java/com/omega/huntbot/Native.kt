package com.omega.huntbot

/**
 * Loads the OpenCV native library before anything uses an org.opencv class.
 *
 * Core's static initializer would do it, but nothing in this app touches Core on the path that
 * builds a Mat, and a Mat is built on the very first frame (Matcher.toWork). Without this the
 * first Mat() throws UnsatisfiedLinkError and the run dies at START.
 *
 * The load never throws out of here: a failure is recorded so the service can log a readable
 * Arabic line and refuse to start, instead of dying with a stack trace nobody sees.
 */
object Native {
    @Volatile private var loaded = false

    @Volatile var opencvError: String? = null
        private set

    fun opencv(): Boolean {
        if (loaded) return true
        synchronized(this) {
            if (loaded) return true
            return try {
                System.loadLibrary("opencv_java4")
                loaded = true
                true
            } catch (t: Throwable) {
                opencvError = t.javaClass.simpleName + ": " + (t.message ?: "فشل تحميل المكتبة")
                false
            }
        }
    }
}
