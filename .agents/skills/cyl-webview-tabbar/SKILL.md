---
name: cyl-webview-tabbar
description: "Use when a task touches the tab bar or the plus button of CYLWebViewController, in the core browser or in an example: flat CYLTabBar, a larger plus button with a custom tap action, contexts that contain CYLWeb."
---

# Flat CYLTabBar with the CYLWeb plus button

Full rule: [docs/instructions/tabbar.md](../../../docs/instructions/tabbar.md) (tag: `tabbar`).

## Steps

1. Read the tag file in full. For an example, read `docs/instructions/examples.md` in full first.
2. Use `CYLFlatDesignTabBar`; register a `CYLPlusButton` subclass without a plus child view controller.
3. Give it its own tap action and a size larger than the other items, on their horizontal centre line (not raised).
4. Set the plus button's and the tab bar's context to a value that contains `CYLWeb`.
5. Verify on the simulator: the button is larger, its tap runs the action, other items still work.
