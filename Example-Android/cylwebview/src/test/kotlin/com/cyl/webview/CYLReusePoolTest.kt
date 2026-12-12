package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

/** [EN] The pool logic of `CYLWebViewPool`, without a WebView. [CN] `CYLWebViewPool` 的复用池逻辑，不涉及 WebView。 */
class CYLReusePoolTest {
    private class Item(val number: Int) {
        var resets = 0
        var destroyed = false
        var usable = true
        var broken = false
    }

    private var created = 0
    private fun pool(maximumSize: Int = 2) = CYLReusePool(
        maximumSize = maximumSize,
        create = { Item(++created) },
        reset = { it.resets += 1; it.usable },
        destroy = { it.destroyed = true },
        isUsable = { !it.broken },
    )

    @Test fun prepareCreatesAheadOfTimeUpToTheMaximum() {
        val pool = pool(maximumSize = 2)
        pool.prepare(5)
        assertEquals(2, pool.idleCount)
        assertEquals(2, created)
        pool.prepare(1)
        assertEquals(2, created)
    }

    @Test fun takeReturnsThePreparedItemThenANewOne() {
        val pool = pool()
        pool.prepare(1)
        val first = pool.take()
        assertEquals(1, first.number)
        assertEquals(0, pool.idleCount)
        assertEquals(2, pool.take().number)
    }

    @Test fun aGivenItemIsResetAndUsedAgain() {
        val pool = pool()
        val item = pool.take()
        assertTrue(pool.give(item))
        assertEquals(1, item.resets)
        assertFalse(item.destroyed)
        assertSame(item, pool.take())
    }

    @Test fun anItemOverTheMaximumIsDestroyed() {
        val pool = pool(maximumSize = 1)
        val first = pool.take()
        val second = pool.take()
        assertTrue(pool.give(first))
        assertFalse(pool.give(second))
        assertTrue(second.destroyed)
        assertEquals(1, pool.idleCount)
    }

    @Test fun anItemThatCannotBeResetIsDestroyed() {
        val pool = pool()
        val item = pool.take().also { it.usable = false }
        assertFalse(pool.give(item))
        assertTrue(item.destroyed)
        assertNotSame(item, pool.take())
    }

    @Test fun givingTheSameItemTwiceKeepsOneCopy() {
        val pool = pool()
        val item = pool.take()
        assertTrue(pool.give(item))
        assertFalse(pool.give(item))
        assertFalse(item.destroyed)
        assertEquals(1, pool.idleCount)
    }

    @Test fun clearDestroysTheIdleItems() {
        val pool = pool()
        val item = pool.take()
        pool.give(item)
        pool.clear()
        assertTrue(item.destroyed)
        assertEquals(0, pool.idleCount)
    }

    @Test fun anItemThatBrokeWhileItWaitedIsNotHandedOut() {
        val pool = pool()
        pool.prepare(2)
        val first = pool.take()
        pool.give(first)
        // [EN] Idle order is now 2, 1. Both break while they wait. [CN] 此时空闲顺序为 2、1；两者在等待期间损坏。
        first.broken = true
        val second = pool.take()
        second.broken = true
        assertFalse(pool.give(second))
        assertTrue(second.destroyed)
        assertEquals(0, second.resets)
        val next = pool.take()
        assertTrue(first.destroyed)
        assertEquals(3, next.number)
        assertEquals(0, pool.idleCount)
    }

    @Test fun aGoneRenderProcessIsHandledOnlyForTheLibrarysWebView() {
        assertTrue(CYLRenderProcessGonePolicy.handles(isCYLWebView = true))
        assertFalse(CYLRenderProcessGonePolicy.handles(isCYLWebView = false))
    }
}
