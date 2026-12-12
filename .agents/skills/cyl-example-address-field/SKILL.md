---
name: cyl-example-address-field
description: "Use when an example, a demo or a container of CYLWebViewController shows or changes the URL address field or the self-check list, or any other input box or tag, on any platform: every input box is CYLSearch's CYLSearchBarView (URL style, added in CYLSearch when missing), the check list and every other tag is a CollectionViewClassifyMenu tag list."
---

# URL address field and check list

Full rule: [docs/instructions/examples.md](../../../docs/instructions/examples.md), rules 10 to 17 (tag: `examples`).

## Steps

1. Read rules 10 to 14 and the status table of [docs/Examples.md](../../../docs/Examples.md).
2. List what the address field must do (rule 11) and look each item up in the public API of CYLSearch on the platform
   (`CYLSearchBarView`: keyboard type, return key, text, focus, cancel). Write down which items exist and which do not.
3. A missing item: add it in CYLSearchViewController's core (a URL field style), on a new branch and worktree of that
   repository, with its tests and a pull request; tell the session that works there; push, then pin the commit here (rule 5).
4. Use the field: the example's Browser screen, and the core's container when the default field belongs to the core
   (rule 13: container only, an overridable method, and build every package that compiles the core's sources again).
5. Show the self-check results as a CollectionViewClassifyMenu tag list fed by the page's `report` data (rule 14). Do not
   change the page for it.
6. Verify on an emulator: type an address with real input, press Go, see the page load (`scripts/origin-test-server.js`
   prints each load); navigate and go Back, the text follows. Then take the screenshots of rule 8 and update the status table.
7. Any other input box is also CYLSearch's field and any other tag is also a CollectionViewClassifyMenu tag (rules 15 and
   16). Before the commit, search the example and container sources for platform text fields and chips (`EditText`,
   `TextField`, `TextInput`, `<input>` in a Mini Program page, `Chip`); replace each hit or record it as a TODO row that
   names the missing library part. The shared web page's own `<input>` is page content (rule 17).
8. iOS is the Mac session's: leave its rows TODO and tell it.
