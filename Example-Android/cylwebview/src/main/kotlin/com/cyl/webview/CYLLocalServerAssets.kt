package com.cyl.webview

import android.content.res.AssetManager

/**
 * [EN] The Android assets as the file source of [CYLLocalServer.assetRoute]: `server.assetRoute("/web/", context.assets.asLocalAssets())`.
 * [CN] 把 Android assets 作为 [CYLLocalServer.assetRoute] 的文件来源：`server.assetRoute("/web/", context.assets.asLocalAssets())`。
 */
fun AssetManager.asLocalAssets(): CYLLocalAssets = CYLLocalAssets { path -> runCatching { open(path) }.getOrNull() }
