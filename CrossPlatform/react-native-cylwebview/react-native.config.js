/**
 * [EN] android/build.gradle compiles the sources of the Android core (Example-Android/cylwebview), so its namespace is
 *      the core's, com.cyl.webview (the core uses com.cyl.webview.R). The CLI reads the package of the React Native
 *      classes from the namespace, so it is given here. iOS: the Swift package in ios/.
 * [CN] android/build.gradle 编译 Android 核心（Example-Android/cylwebview）的源码，因此 namespace 是核心的 com.cyl.webview
 *      （核心使用 com.cyl.webview.R）。CLI 从 namespace 读取 React Native 类所在的包，故在此给出。iOS：ios/ 中的 Swift 包。
 */
module.exports = {
  dependency: {
    platforms: {
      ios: {},
      android: {
        packageName: 'com.cylwebview',
        packageImportPath: 'import com.cylwebview.CylwebviewViewPackage;',
        packageInstance: 'new CylwebviewViewPackage()',
      },
    },
  },
};
