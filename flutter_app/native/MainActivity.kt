package com.rollsixx.tacet_discords_dev

import android.app.Activity
import android.content.pm.ApplicationInfo
import android.content.Intent
import android.content.res.AssetManager
import android.net.Uri
import android.view.View
import android.webkit.JavascriptInterface
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Proxy
import java.net.ServerSocket
import java.net.Socket
import java.net.URI
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.ConcurrentHashMap

class MainActivity : FlutterActivity() {
    private var fileCallback: ValueCallback<Array<Uri>>? = null
    private val pickerRequest = 9021

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if ((applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "tacet/scanner", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
                override fun create(context: android.content.Context, viewId: Int, args: Any?): PlatformView {
                    val origin = (args as? Map<*, *>)?.get("origin") as? String ?: ""
                    return ScannerView(this@MainActivity, origin)
                }
            })
    }
    fun chooseImage(callback: ValueCallback<Array<Uri>>): Boolean {
        fileCallback?.onReceiveValue(null)
        fileCallback = callback
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/png", "image/jpeg", "image/webp"))
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
        }
        return try {
            startActivityForResult(intent, pickerRequest)
            true
        } catch (_: Exception) {
            cancelPicker()
            true
        }
    }
    fun cancelPicker() {
        fileCallback?.onReceiveValue(null)
        fileCallback = null
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickerRequest) return
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        fileCallback?.onReceiveValue(if (uri != null && uri.scheme == "content") arrayOf(uri) else null)
        fileCallback = null
    }
    override fun onDestroy() {
        cancelPicker()
        super.onDestroy()
    }
}

/** The original OCR engine runs in an actual browser context. Serve only
 * packaged, non-private resources over an ephemeral device-loopback port.
 * There are no upload routes, remote URLs, filesystem access or cookies here. */
private class ScannerAssets(private val assets: AssetManager) {
    private val listener = ServerSocket().apply { bind(InetSocketAddress(InetAddress.getByName("127.0.0.1"), 0), 8) }
    private val pool = ThreadPoolExecutor(4, 4, 0L, TimeUnit.MILLISECONDS, ArrayBlockingQueue<Runnable>(16))
    private val sockets = ConcurrentHashMap.newKeySet<Socket>()
    val origin = "http://127.0.0.1:" + listener.localPort
    private val allowed = Regex("^/(scanner-engine/(index\\.html|scanner\\.js|scanner\\.css)|ocr/(worker\\.min\\.js|core/[a-zA-Z0-9._-]+|lang/eng\\.traineddata\\.gz))$")
    init {
        Thread {
            while (!listener.isClosed) {
                try {
                    val socket = listener.accept()
                    sockets.add(socket)
                    try { pool.execute { try { handle(socket) } finally { sockets.remove(socket) } } }
                    catch (_: Exception) { sockets.remove(socket); socket.close() }
                } catch (_: Exception) { break }
            }
        }.apply { isDaemon = true; start() }
    }
    private fun line(input: java.io.InputStream): String {
        val b = ByteArrayOutputStream()
        while (b.size() < 8192) {
            val c = input.read()
            if (c < 0 || c == 10) return b.toString("US-ASCII").trimEnd('\r')
            b.write(c)
        }
        throw IllegalArgumentException("Long HTTP line")
    }
    private fun handle(socket: Socket) {
        socket.use { s ->
            try {
                s.soTimeout = 5000
                val input = s.getInputStream().buffered()
                val output = s.getOutputStream().buffered()
                val request = line(input).split(' ')
                var host = ""
                var terminated = false
                repeat(48) {
                    if (!terminated) {
                        val header = line(input)
                        if (header.isEmpty()) terminated = true
                        else if (header.startsWith("Host:", true)) host = header.substringAfter(':').trim()
                    }
                }
                val path = request.getOrNull(1)?.substringBefore('?') ?: ""
                val method = request.firstOrNull()
                if (!terminated || host != "127.0.0.1:" + listener.localPort ||
                    request.size != 3 || method !in listOf("GET", "HEAD") || !allowed.matches(path) ||
                    path.contains("..")) {
                    output.write("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".toByteArray())
                    output.flush()
                    return
                }
                val resource = try { assets.open("tacet-scanner" + path) } catch (_: Exception) { null }
                if (resource == null) {
                    output.write("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".toByteArray())
                } else {
                    resource.use { body ->
                        val mime = when {
                            path.endsWith(".html") -> "text/html; charset=utf-8"
                            path.endsWith(".js") -> "application/javascript"
                            path.endsWith(".css") -> "text/css"
                            path.endsWith(".wasm") -> "application/wasm"
                            else -> "application/octet-stream"
                        }
                        // Packaged assets are bounded at build time. Explicit HTTP
                        // length avoids ambiguous end-of-stream behavior in WebView.
                        val bytes = body.readBytes()
                        check(bytes.size <= 32 * 1024 * 1024)
                        output.write(("HTTP/1.1 200 OK\r\nContent-Type: " + mime +
                            "\r\nContent-Length: " + bytes.size +
                            "\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n").toByteArray())
                        if (method == "GET") output.write(bytes)
                    }
                }
                output.flush()
            } catch (_: Exception) { /* closed or malformed local connection */ }
        }
    }
    fun close() {
        listener.close()
        pool.shutdownNow()
        sockets.forEach { try { it.close() } catch (_: Exception) {} }
        sockets.clear()
    }
}

/** Optional preview sends only validated crops to a configured isolated
 * gateway. A marker-bearing health response is required before any POST. */
private class ScannerBridge(configured: String) {
    private val stage = safeOrigin(configured)
    @Volatile private var disposed = false
    @JavascriptInterface fun connected(): Boolean = !disposed && stage != null
    fun close() { disposed = true }
    private fun safeOrigin(value: String): URI? {
        return try {
            val u = URI(value)
            if (u.scheme != "http" || u.port != 3210 || u.userInfo != null || u.query != null ||
                u.fragment != null || !(u.path.isNullOrEmpty() || u.path == "/")) return null
            val host = u.host ?: return null
            if (host == "localhost" || host == "127.0.0.1") return u
            val parts = host.split('.')
            if (parts.size != 4 || parts.any { (it.toIntOrNull() ?: -1) !in 0..255 || it.toIntOrNull().toString() != it }) return null
            val a = parts[0].toInt(); val b = parts[1].toInt()
            if (a == 10 || a == 172 && b in 16..31 || a == 192 && b == 168) u else null
        } catch (_: Exception) { null }
    }
    private fun request(path: String, body: ByteArray? = null): JSONObject {
        check(!disposed)
        val origin = stage ?: error("Disconnected")
        val connection = origin.resolve(path).toURL().openConnection(Proxy.NO_PROXY) as HttpURLConnection
        try {
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 10000
            connection.readTimeout = 30000
            connection.useCaches = false
            connection.setRequestProperty("Accept", "application/json")
            if (body != null) {
                connection.requestMethod = "POST"
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.setFixedLengthStreamingMode(body.size)
                connection.outputStream.use { it.write(body) }
            }
            check(connection.responseCode == 200 && connection.getHeaderField("X-Tacet-Environment") == "isolated-local")
            check(connection.contentType?.substringBefore(';')?.trim() == "application/json")
            val output = ByteArrayOutputStream()
            connection.inputStream.use { input ->
                val buffer = ByteArray(8192)
                while (true) {
                    val size = input.read(buffer)
                    if (size < 0) break
                    check(output.size() + size <= 2100000)
                    output.write(buffer, 0, size)
                }
            }
            return JSONObject(output.toString("UTF-8"))
        } finally { connection.disconnect() }
    }
    @JavascriptInterface fun preview(payload: String): String {
        return try {
            check(connected())
            val body = payload.toByteArray(Charsets.UTF_8)
            check(body.size <= 2100000)
            val objectValue = JSONObject(payload)
            check(objectValue.length() == 1)
            val slots = objectValue.getJSONArray("slots")
            check(slots.length() == 5)
            for (i in 0 until slots.length()) {
                val slot = slots.getJSONObject(i)
                check(slot.length() == 4 && slot.getInt("slot") == i + 1 && slot.getInt("cost") in listOf(1,3,4))
                for (key in listOf("portrait","sonata")) check(slot.getString(key).startsWith("data:image/png;base64,"))
            }
            check(request("/api/health").getString("database") == "ready")
            request("/api/scan/identities", body).toString()
        } catch (_: Exception) { "{}" }
    }
}
private class ScannerView(private val activity: MainActivity, configured: String) : PlatformView {
    private val server = ScannerAssets(activity.assets)
    private val bridge = ScannerBridge(configured)
    private val page = server.origin + "/scanner-engine/index.html"
    private val view = WebView(activity)
    init {
        view.setBackgroundColor(android.graphics.Color.rgb(9,11,15))
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = true
            javaScriptCanOpenWindowsAutomatically = false
            setSupportMultipleWindows(false)
            mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
        }
        view.addJavascriptInterface(bridge, "TacetNativeScanner")
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest): Boolean =
                request.url.toString() != page
            @Suppress("DEPRECATION")
            override fun shouldOverrideUrlLoading(view: WebView?, url: String): Boolean = url != page
            override fun shouldInterceptRequest(view: WebView?, request: WebResourceRequest): WebResourceResponse? {
                val url = request.url
                // Inline image and embedded WASM data are local, not network requests.
                // Android invokes interception for data: URLs as well as HTTP.
                if (url.scheme == "data") return null
                if (url.scheme == "http" && url.host == "127.0.0.1" && url.port == URI(server.origin).port) return null
                return WebResourceResponse("text/plain", "UTF-8", 403, "Blocked", emptyMap(), ByteArrayInputStream(ByteArray(0)))
            }
        }
        view.webChromeClient = object : WebChromeClient() {
            override fun onShowFileChooser(webView: WebView?, filePathCallback: ValueCallback<Array<Uri>>, fileChooserParams: FileChooserParams?): Boolean =
                activity.chooseImage(filePathCallback)
        }
        view.loadUrl(page)
    }
    override fun getView(): View = view
    override fun dispose() {
        activity.cancelPicker()
        bridge.close()
        view.removeJavascriptInterface("TacetNativeScanner")
        view.stopLoading()
        view.destroy()
        server.close()
    }
}
