# Tab bar and plus button (tag: `tabbar`)

Full text of the `tabbar` rules; [AGENTS.md](../../AGENTS.md) keeps the summary. Added 2026-12-14 by the owner (the verbatim
prompt is in [docs/Lifecycle.md](../Lifecycle.md), task of 2026-12-14). Read this file when a task touches a tab bar.

1. **CYLTabBar in the flat style** (`CYLFlatDesignTabBar`), in the core browser and in every example.
2. **With a plus button that is not a PlusChildViewController**: it takes a custom tap action.
3. **The plus button is larger than the other tab bar items**, to show what a plus button can do.
4. **Both contexts contain the keyword `CYLWeb`**: the plus button's context and the tab bar's context, which tells them
   apart from the CYLTabBar of other projects.
5. **On the horizontal centre line of the other items** (owner, 2026-12-14): the plus button is not raised above the bar;
   its centre is level with the other items' icons.

6. (Owner, 2026-12-15) A first-level page (root of its navigation stack) shows no back button; only level 2 and deeper show back. This narrows the ✕ of rule 1/#11 to level 2 and deeper.
