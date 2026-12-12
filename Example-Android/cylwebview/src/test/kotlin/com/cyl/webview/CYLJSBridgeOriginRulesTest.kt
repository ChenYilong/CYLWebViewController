package com.cyl.webview

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CYLJSBridgeOriginRulesTest {
    private fun matches(rule: String, url: String?) = CYLJSBridgeOriginRules.matches(setOf(rule), url)

    @Test
    fun theStarRuleMatchesEverything() {
        assertTrue(matches("*", "https://evil.example/x"))
        assertTrue(matches("*", "about:blank"))
        assertTrue(matches("*", null))
    }

    @Test
    fun anExactOriginMatchesSchemeHostAndPort() {
        assertTrue(matches("https://example.com", "https://example.com/a?b#c"))
        assertTrue(matches("https://example.com", "https://EXAMPLE.com:443/"))
        assertTrue(matches("https://example.com", "https://user:pw@example.com/"))
        assertFalse(matches("https://example.com", "http://example.com/"))
        assertFalse(matches("https://example.com", "https://example.com:8443/"))
        assertFalse(matches("https://example.com", "https://example.com.evil.test/"))
        assertFalse(matches("https://example.com", "https://sub.example.com/"))
        assertTrue(matches("https://example.com:8443", "https://example.com:8443/a"))
    }

    @Test
    fun aWildcardMatchesSubdomainsOnly() {
        assertTrue(matches("https://*.example.com", "https://a.example.com/"))
        assertTrue(matches("https://*.example.com", "https://a.b.example.com/"))
        assertFalse(matches("https://*.example.com", "https://example.com/"))
        assertFalse(matches("https://*.example.com", "https://badexample.com/"))
    }

    @Test
    fun aSchemeAloneMatchesEveryUrlOfThatScheme() {
        assertTrue(matches("file://", "file:///android_asset/web/index.html"))
        assertFalse(matches("file://", "https://example.com/"))
    }

    @Test
    fun urlsWithoutAnOriginMatchNoNamedRule() {
        assertFalse(matches("https://example.com", "about:blank"))
        assertFalse(matches("https://example.com", "data:text/html,x"))
        assertFalse(matches("https://example.com", null))
        assertFalse(matches("https://example.com", "https://example.com:notaport/"))
    }

    @Test
    fun ipv6Hosts() {
        assertTrue(matches("http://[::1]:8080", "http://[::1]:8080/a"))
        assertFalse(matches("http://[::1]:8080", "http://[::1]/a"))
        assertTrue(matches("http://[::1]", "http://[::1]/a"))
    }
}
