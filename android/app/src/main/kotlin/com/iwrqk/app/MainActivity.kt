package com.iwrqk.app

import android.app.Dialog
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.ViewGroup
import android.view.Window
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var solving = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "iwrqk/cloudflare")
            .setMethodCallHandler { call, result ->
                if (call.method == "solve") {
                    val url = call.argument<String>("url")
                        ?: "https://api.iwara.tv/rules"
                    solveChallenge(url, result)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun clearanceCookie(): String? {
        val manager = CookieManager.getInstance()
        val urls = listOf(
            "https://api.iwara.tv",
            "https://www.iwara.tv",
            "https://iwara.tv"
        )
        for (u in urls) {
            val cookies = manager.getCookie(u)
            if (cookies != null && cookies.contains("cf_clearance=")) {
                return cookies
            }
        }
        return null
    }

    private fun solveChallenge(url: String, result: MethodChannel.Result) {
        if (solving) {
            result.success(null)
            return
        }
        solving = true
        val handler = Handler(Looper.getMainLooper())

        val dialog = Dialog(this, android.R.style.Theme_Black_NoTitleBar_Fullscreen)
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)

        val root = LinearLayout(this)
        root.orientation = LinearLayout.VERTICAL
        root.setBackgroundColor(Color.WHITE)

        val hint = TextView(this)
        hint.text = "Cloudflare 验证：请等待自动验证完成，如出现复选框请勾选。验证通过后将自动关闭。"
        hint.textSize = 15f
        hint.setTextColor(Color.DKGRAY)
        hint.setPadding(32, 40, 32, 24)
        root.addView(
            hint,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        )

        val webView = WebView(this)
        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.settings.databaseEnabled = true
        webView.settings.loadWithOverviewMode = true
        webView.settings.useWideViewPort = true
        // Keep the WebView's own User-Agent: cf_clearance is bound to
        // it, and Dart replays exactly this UA on API requests.
        val userAgent = webView.settings.userAgentString ?: ""
        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(webView, true)
        webView.webChromeClient = WebChromeClient()
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                view: WebView?,
                request: WebResourceRequest?
            ): Boolean = false
        }
        root.addView(
            webView,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        )

        val closeButton = Button(this)
        closeButton.text = "取消验证"
        root.addView(
            closeButton,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        )

        dialog.setContentView(root)
        dialog.setCancelable(false)

        var finished = false
        fun finish(cookie: String?) {
            if (finished) return
            finished = true
            solving = false
            handler.removeCallbacksAndMessages(null)
            try {
                webView.stopLoading()
                webView.destroy()
            } catch (_: Exception) {
            }
            try {
                dialog.dismiss()
            } catch (_: Exception) {
            }
            if (cookie != null) {
                result.success(
                    mapOf("cookie" to cookie, "userAgent" to userAgent)
                )
            } else {
                result.success(null)
            }
        }

        closeButton.setOnClickListener { finish(null) }

        // If a still-valid clearance cookie already exists, the page
        // load below will simply succeed; polling picks it up.
        val startedAt = System.currentTimeMillis()
        val poll = object : Runnable {
            override fun run() {
                if (finished) return
                val cookie = clearanceCookie()
                val title = webView.title ?: ""
                val elapsed = System.currentTimeMillis() - startedAt
                // Require the challenge page to be gone (title no
                // longer "Just a moment...") so we don't return a
                // stale cookie that Cloudflare just rejected, unless
                // we have waited long enough for a fresh one.
                if (cookie != null &&
                    (!title.contains("Just a moment", ignoreCase = true) || elapsed > 20000)
                ) {
                    CookieManager.getInstance().flush()
                    finish(cookie)
                    return
                }
                if (elapsed > 180000) {
                    finish(null)
                    return
                }
                handler.postDelayed(this, 1000)
            }
        }

        dialog.show()
        // Clear any stale clearance first so the challenge re-runs
        // and issues a fresh cookie bound to this WebView/IP.
        CookieManager.getInstance().removeAllCookies {
            handler.post {
                webView.loadUrl(url)
                handler.postDelayed(poll, 1500)
            }
        }
    }
}
