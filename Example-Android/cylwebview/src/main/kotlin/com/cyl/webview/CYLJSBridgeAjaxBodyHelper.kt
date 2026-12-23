package com.cyl.webview

import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.URLEncoder
import java.security.SecureRandom

/**
 * [EN] Decodes base64 text. The engine uses `android.util.Base64` (`java.util.Base64` needs API 26, the library's
 *      minSdk is 23); a unit test on the JVM passes its own decoder.
 * [CN] 解码 base64 文本。引擎使用 `android.util.Base64`（`java.util.Base64` 需要 API 26，本库 minSdk 为 23）；
 *      JVM 上的单元测试传入自己的解码器。
 */
fun interface CYLJSBridgeBase64Decoder {
    fun decode(text: String): ByteArray
}

/**
 * [EN] The body of a request, as the `send` message of the Ajax hook describes it. Port of the iOS
 *      `CYLJSBridgeAjaxBodyHelper`: `{bodyType: "String" | "Blob" | "ArrayBuffer" | "FormData", formEnctype, value}`.
 * [CN] 请求的 body，由 Ajax hook 的 `send` 消息描述。移植自 iOS 的 `CYLJSBridgeAjaxBodyHelper`：
 *      `{bodyType: "String" | "Blob" | "ArrayBuffer" | "FormData", formEnctype, value}`。
 */
object CYLJSBridgeAjaxBodyHelper {
    /**
     * [EN] The bytes to send and the Content-Type they need.
     * [CN] 要发送的字节及其所需的 Content-Type。
     *
     * @property contentType [EN] null: the page's own header stays. [CN] 为 null 时保留页面自己设置的请求头。
     * @property overridesContentType [EN] true for a multipart body: its Content-Type carries the boundary, so it
     *   replaces what the page set. [CN] multipart body 为 true：其 Content-Type 带有 boundary，因此覆盖页面设置的值。
     */
    class Body(val bytes: ByteArray, val contentType: String?, val overridesContentType: Boolean)

    /**
     * [EN] The body of [bodyRequest], or null when the request has none.
     * [CN] [bodyRequest] 对应的 body；没有 body 时返回 null。
     */
    private val FORM_TYPES = setOf("application/x-www-form-urlencoded", "multipart/form-data", "text/plain")

    @JvmStatic
    fun body(bodyRequest: JSONObject?, base64: CYLJSBridgeBase64Decoder): Body? {
        if (bodyRequest == null || bodyRequest.isNull("value")) return null
        val value = bodyRequest.get("value")
        return when (bodyRequest.optString("bodyType", "String")) {
            "Blob", "ArrayBuffer" -> Body(dataFromBase64(value, base64), null, false)
            "FormData" -> formData(value as? JSONObject, bodyRequest.optString("formEnctype", ""), base64)
            else -> {
                // [EN] Only a form type becomes the Content-Type: the value comes from the page. [CN] 只有表单类型会成为 Content-Type：该值来自页面。
                val enctype = bodyRequest.optString("formEnctype", "").takeIf { it in FORM_TYPES }
                Body(value.toString().toByteArray(Charsets.UTF_8), enctype, false)
            }
        }
    }

    // [EN] The text may be a data URL (`data:text/plain;base64,…`, what `FileReader.readAsDataURL` gives).
    // [CN] 文本可能是 data URL（`data:text/plain;base64,…`，即 `FileReader.readAsDataURL` 的结果）。
    private fun dataFromBase64(value: Any?, base64: CYLJSBridgeBase64Decoder): ByteArray {
        val text = value as? String ?: return ByteArray(0)
        val parts = text.split(",")
        var encoded = (if (parts.size == 2) parts[1] else text).filterNot { it.isWhitespace() }
        encoded += "=".repeat((4 - encoded.length % 4) % 4)
        return try {
            base64.decode(encoded)
        } catch (e: IllegalArgumentException) {
            ByteArray(0)
        }
    }

    // [EN] `{fileKeys: [key…], formData: [[key, value]…]}`; the value of a file key is
    //      `{name, type, size, lastModified, data}` with `data` as base64.
    // [CN] `{fileKeys: [key…], formData: [[key, value]…]}`；文件 key 的值为 `{name, type, size, lastModified, data}`，
    //      其中 `data` 为 base64。
    private fun formData(json: JSONObject?, formEnctype: String, base64: CYLJSBridgeBase64Decoder): Body {
        val fileKeys = HashSet<String>()
        val keys = json?.optJSONArray("fileKeys") ?: JSONArray()
        for (i in 0 until keys.length()) fileKeys.add(keys.optString(i))
        val entries = json?.optJSONArray("formData") ?: JSONArray()

        if (formEnctype == "multipart/form-data") {
            val boundary = "----CYLJSBridgeFormBoundary" + randomHex()
            val out = ByteArrayOutputStream()
            fun write(text: String) = out.write(text.toByteArray(Charsets.UTF_8))
            for (i in 0 until entries.length()) {
                val pair = entries.optJSONArray(i) ?: continue
                if (pair.length() < 2) continue
                val key = pair.optString(0)
                val file = if (fileKeys.contains(key)) pair.optJSONObject(1) else null
                write("--$boundary\r\n")
                if (file != null) {
                    val fileName = file.optString("name", "").ifEmpty { key }
                    val type = file.optString("type", "").ifEmpty { "application/octet-stream" }
                    write("Content-Disposition: form-data; name=\"${quoted(key)}\"; filename=\"${quoted(fileName)}\"\r\n")
                    write("Content-Type: $type\r\n\r\n")
                    out.write(dataFromBase64(file.opt("data"), base64))
                } else {
                    write("Content-Disposition: form-data; name=\"${quoted(key)}\"\r\n\r\n")
                    write(pair.get(1).toString())
                }
                write("\r\n")
            }
            write("--$boundary--\r\n")
            return Body(out.toByteArray(), "multipart/form-data; boundary=$boundary", true)
        }

        // [EN] Not multipart: a file is sent as its name, as a browser does.
        // [CN] 非 multipart：文件以文件名发送，与浏览器一致。
        val fields = ArrayList<String>()
        for (i in 0 until entries.length()) {
            val pair = entries.optJSONArray(i) ?: continue
            if (pair.length() < 2) continue
            val key = pair.optString(0)
            val file = if (fileKeys.contains(key)) pair.optJSONObject(1) else null
            val value = file?.optString("name", "")?.ifEmpty { key } ?: pair.get(1).toString()
            fields.add(percentEscaped(key) + "=" + percentEscaped(value))
        }
        return if (formEnctype == "text/plain") {
            Body(fields.joinToString("\r\n").toByteArray(Charsets.UTF_8), "text/plain", false)
        } else {
            Body(fields.joinToString("&").toByteArray(Charsets.UTF_8), "application/x-www-form-urlencoded", false)
        }
    }

    private fun quoted(text: String): String = text.replace("\"", "%22").replace("\r", "%0D").replace("\n", "%0A")

    private fun percentEscaped(text: String): String = URLEncoder.encode(text, "UTF-8").replace("+", "%20")

    private fun randomHex(): String {
        val bytes = ByteArray(8)
        SecureRandom().nextBytes(bytes)
        return bytes.joinToString("") { "%02x".format(it) }
    }
}
