// [EN] The page lifecycle of CYLWebViewContainer (Android: CYLWebViewPageLifecycleTest). Every test runs twice: with a
//      stand-in for the registry, and with the real CYLDeallocBlockExecutor registry of the vendored checkout
//      (vendor/, made by scripts/sync-sub-repositories.sh; skipped when it is absent, as on CI).
// [CN] CYLWebViewContainer 的页面生命周期（Android：CYLWebViewPageLifecycleTest）。每个测试运行两次：一次使用注册表的替身，
//      一次使用 vendor/ 检出中真实的 CYLDeallocBlockExecutor 注册表（由 scripts/sync-sub-repositories.sh 生成；不存在时跳过，例如 CI）。
import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import './cyl-ts-import.mjs';

const { CYLWebViewPageLifecycle } = await import('../src/main/ets/CYLWebViewPageLifecycle.ts');

// [EN] The stand-in: blocks per page, in the order they were added; a key replaces. [CN] 替身：按页面保存 block，保持添加顺序；key 相同则替换。
function standInCleanups() {
  const blocks = new Map();
  let next = 1;
  const of = (page) => blocks.get(page) ?? blocks.set(page, []).get(page);
  return {
    count: (page) => of(page).length,
    add: (page, cleanup, key) => {
      const kept = of(page).filter((block) => key === undefined || block.key !== key);
      kept.push({ identifier: next, cleanup, key });
      blocks.set(page, kept);
      return next++;
    },
    cancel: (page, identifier) => {
      const kept = of(page).filter((block) => block.identifier !== identifier);
      const removed = kept.length !== of(page).length;
      blocks.set(page, kept);
      return removed;
    },
    run: (page) => {
      const list = of(page);
      blocks.set(page, []);
      list.forEach((block) => block.cleanup());
    }
  };
}

// [EN] The same four calls as the class in CYLWebViewContainer.ets. [CN] 与 CYLWebViewContainer.ets 中的类相同的四个调用。
const registryFile = new URL('../../vendor/CYLSearchViewController/vendor/cyldeallocblockexecutor/src/main/ets/registry.ts', import.meta.url);
const hasLibrary = existsSync(registryFile);
const { LifecycleRegistry } = hasLibrary ? await import(registryFile.href) : {};
function libraryCleanups() {
  return {
    count: (page) => LifecycleRegistry.of(page).blockCount,
    add: (page, cleanup, key) => LifecycleRegistry.of(page).addDeallocCallback(() => cleanup(), { key }),
    cancel: (page, identifier) => LifecycleRegistry.of(page).cancelDeallocCallback({ identifier }),
    run: (page) => LifecycleRegistry.of(page).runDealloc()
  };
}

const variants = [
  { name: 'stand-in', make: standInCleanups, skip: false },
  { name: 'CYLDeallocBlockExecutor', make: libraryCleanups, skip: hasLibrary ? false : 'vendor/ is absent: run scripts/sync-sub-repositories.sh' }
];

for (const variant of variants) {
  const options = { skip: variant.skip };
  const title = (text) => text + ' (' + variant.name + ')';

  test(title('a cleanup runs once when the next page starts'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    lifecycle.addPageCleanup(() => released.push('listener'));
    lifecycle.addPageCleanup(() => released.push('timer'));
    assert.equal(lifecycle.pageCleanupCount, 2);
    assert.deepEqual(released, []);
    const first = lifecycle.currentPage;
    lifecycle.pageStarted(); // a navigation
    assert.deepEqual(released, ['listener', 'timer']);
    assert.notEqual(lifecycle.currentPage, first);
    assert.equal(lifecycle.currentPage.index, first.index + 1);
    assert.equal(lifecycle.pageCleanupCount, 0);
    lifecycle.pageStarted(); // a reload
    assert.deepEqual(released, ['listener', 'timer']);
  });

  test(title('a cleanup belongs to the page it was registered for'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    lifecycle.addPageCleanup(() => released.push('page 0'));
    lifecycle.pageStarted();
    lifecycle.addPageCleanup(() => released.push('page 1'));
    assert.deepEqual(released, ['page 0']);
    lifecycle.pageStarted(); // a reload is a new page
    assert.deepEqual(released, ['page 0', 'page 1']);
  });

  test(title('destroy runs the cleanups of the current page once'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    lifecycle.pageStarted();
    lifecycle.addPageCleanup(() => released.push('page 1'));
    lifecycle.destroy();
    lifecycle.destroy();
    lifecycle.pageStarted();
    assert.deepEqual(released, ['page 1']);
    assert.equal(lifecycle.isDestroyed, true);
    assert.equal(lifecycle.pageCleanupCount, 0);
  });

  test(title('a cleanup registered after destroy runs at once'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    lifecycle.destroy();
    assert.equal(lifecycle.addPageCleanup(() => released.push('late')), 0);
    assert.deepEqual(released, ['late']);
  });

  test(title('a key replaces the cleanup registered before under it'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    lifecycle.addPageCleanup(() => released.push('first'), 'engine');
    lifecycle.addPageCleanup(() => released.push('second'), 'engine');
    assert.equal(lifecycle.pageCleanupCount, 1);
    lifecycle.pageStarted();
    assert.deepEqual(released, ['second']);
  });

  test(title('a cancelled cleanup does not run'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    const identifier = lifecycle.addPageCleanup(() => released.push('cancelled'));
    assert.equal(lifecycle.cancelPageCleanup(identifier), true);
    assert.equal(lifecycle.cancelPageCleanup(identifier), false);
    lifecycle.pageStarted();
    assert.deepEqual(released, []);
  });

  test(title('a cleanup may register a cleanup for the page that starts'), options, () => {
    const lifecycle = new CYLWebViewPageLifecycle(variant.make());
    const released = [];
    lifecycle.addPageCleanup(() => released.push('page ' + lifecycle.currentPage.index));
    lifecycle.pageStarted();
    lifecycle.addPageCleanup(() => released.push('page ' + lifecycle.currentPage.index));
    lifecycle.destroy();
    assert.deepEqual(released, ['page 0', 'page 1']);
  });
}

test('a lost render process is reloaded, and a second one soon after shows the error instead', async () => {
  const { CYL_RENDER_RELOAD_QUIET_MS, cylRenderReloadAllowed } = await import('../src/main/ets/CYLWebViewPageLifecycle.ts');
  assert.equal(cylRenderReloadAllowed(0, 5), true);
  assert.equal(cylRenderReloadAllowed(1000, 1000 + CYL_RENDER_RELOAD_QUIET_MS - 1), false);
  assert.equal(cylRenderReloadAllowed(1000, 1000 + CYL_RENDER_RELOAD_QUIET_MS), true);
});

// [EN] The wiring is ArkTS, which node cannot run: its text is checked. [CN] 接线代码是 ArkTS，node 无法运行：只检查其文本。
test('the web view handles the end of its render process', async () => {
  const { readFileSync } = await import('node:fs');
  const view = readFileSync(new URL('../src/main/ets/CYLWebView.ets', import.meta.url), 'utf8');
  assert.match(view, /\.onRenderExited\(/);
  assert.match(view, /cylRenderReloadAllowed\(/);
});
