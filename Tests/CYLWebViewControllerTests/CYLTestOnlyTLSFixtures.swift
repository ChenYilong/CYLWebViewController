import Foundation

/// [EN] TEST-ONLY TLS material for `CYLJSBridgeNetworkEngineTLSTests`. NOTHING here protects anything: the CA and both server keys were made for these tests only (a CA named
///      "CYL Test CA (tests only)", valid for 100 years: 2026-12-24 to 2126-11-30), are published in this repository, and must never be trusted by an app or by a device. The server certificates
///      are for the names `cyl-tls-ok.test` and `cyl-tls-other.test` (subjectAltName), signed by that CA, valid for 825 days (until 2029-03-28; measured with the libcurl engine on the iOS 26.5 simulator: a server certificate valid for 3650 days is refused with CURLcode 60, 365 and 825 days are accepted, so 825 is the longest tried; make new ones with the commands below when they expire); the PKCS#12 password is `cyltest`.
///      Made with: `openssl req -x509 -newkey rsa:2048 -nodes -days 36500 -subj "/CN=CYL Test CA (tests only)"` for the CA, and per name a key, a request and
///      `openssl x509 -req -CA ca.pem -CAkey ca.key -days 825` with an extension file that holds `subjectAltName=DNS:<name>`, `extendedKeyUsage=serverAuth` and `basicConstraints=CA:FALSE`, then `openssl pkcs12 -export -passout pass:cyltest -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1` (the older 3DES / SHA-1 settings: the identity made with the newer defaults did not load on the iOS 17.5 simulator).
///      The CA's private key was not kept: to make new server certificates, make a new CA and replace `caPEM` too.
/// [CN] 仅供 `CYLJSBridgeNetworkEngineTLSTests` 使用的 TLS 材料。这里的任何东西都不保护任何东西：CA 与两个服务器密钥都只为这些测试生成（CA 名为
///      "CYL Test CA (tests only)"，有效期 100 年：2026-12-24 至 2126-11-30），已公开在本仓库中，任何应用或设备都绝不能信任它。服务器证书对应域名
///      `cyl-tls-ok.test` 与 `cyl-tls-other.test`（subjectAltName），由该 CA 签发，有效期 825 天（至 2029-03-28；在 iOS 26.5 模拟器上用 libcurl 引擎实测：有效期 3650 天的服务器证书被拒绝（CURLcode 60），365 与 825 天被接受，所以 825 是试过的最长值；到期后用下面的命令重新生成）；PKCS#12 的密码是 `cyltest`，以较旧的 3DES / SHA-1 设置导出（用较新的默认设置导出的身份在 iOS 17.5 模拟器上无法加载）。
enum CYLTestOnlyTLSFixtures {
    static let password = "cyltest"
    /// [EN] The CA certificate (PEM): the file that `caFilePath` points to. [CN] CA 证书（PEM）：`caFilePath` 指向的文件。
    static let caPEM = """
-----BEGIN CERTIFICATE-----
MIIDGDCCAgCgAwIBAgIUTlFX4WSHIeMjbePbqWSYarj2sCIwDQYJKoZIhvcNAQEL
BQAwIzEhMB8GA1UEAwwYQ1lMIFRlc3QgQ0EgKHRlc3RzIG9ubHkpMCAXDTI2MTIy
NDIwMTc0N1oYDzIxMjYxMTMwMjAxNzQ3WjAjMSEwHwYDVQQDDBhDWUwgVGVzdCBD
QSAodGVzdHMgb25seSkwggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIBAQCw
TJ9g52rLdBl8XNqtiUwmLaEcGYZ/f32J+Ek2Ezphut41jNejjwPqrgRIccZKCRlh
3xPt9+1vaWccdJNw7PpwaQlml/yOzHDuDplOAAkyZQJrVfV+MDZOrStAdfFWrV54
nnp8ubyVTfXQBgjQBbxH2X9l4UQySxGl6LEnVqByx3CSO4a45JA/LaHMb8KdU6m0
EwCTjV4Czz2CPWSblyhUGa9V/u3KiqUC5K2H7NazIiFWHlWalc3f0a2AQFTZfgmt
W3Chkwytb2L3cELoui/aZRYUH2x/CwB/EXnU+XU35phDn+j8Tkb0vopMavvf1Lzc
xNG/xYxmI0b/DHK37TRvAgMBAAGjQjBAMB0GA1UdDgQWBBQCED5E+BNENB/2acRI
He0mGx1GVzAPBgNVHRMBAf8EBTADAQH/MA4GA1UdDwEB/wQEAwIBBjANBgkqhkiG
9w0BAQsFAAOCAQEANnWd54Lp5asuLrszDuar3mjDwphyJ/uX6i/fOMYIXxYdmpI7
PRvmFheEHWksexjY9HmvyFBO7pfCLR4YG+ecuSdQy8j5y8VISu1fvY6D/XxYhcQ6
/0j9Sf/aaj7+Wiq4KZSTh8J+z1xmrxvX9HG5KuJNXAErgq38eP1Dey7GRVxfEMD+
p5On9d4xATHdfBD12KsU0jJcUhz4NSnhmEIJgzqwcEKhfhA9TYnk9QOuPYmo9Src
zWVBBdhIub7sRxX/W+wWlW7k4DMV9ZOOILCbV9yNzwlyuUge/HLpwhRBt1gOSPYd
X1aXFlfRohwBW13P3m1QLoPyYzQl5BWkWGVCVw==
-----END CERTIFICATE-----
"""
    /// [EN] Server identity (key and certificate) for `cyl-tls-ok.test`, PKCS#12, base64. [CN] `cyl-tls-ok.test` 的服务器身份（密钥与证书），PKCS#12，base64。
    static let okP12Base64 = """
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
"""
    /// [EN] Server identity for `cyl-tls-other.test`, PKCS#12, base64. [CN] `cyl-tls-other.test` 的服务器身份，PKCS#12，base64。
    static let otherP12Base64 = """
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
"""
}
