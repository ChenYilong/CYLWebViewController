package com.cyl.webview.example

import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import com.cyl.classifymenu.CYLIndexPath
import com.cyl.classifymenu.CYLMenuDataSource
import com.cyl.classifymenu.CYLMenuDelegate
import com.cyl.classifymenu.CYLMenuSelectionMode
import com.cyl.classifymenu.CYLTagListView
import com.cyl.search.CYLSearchBarPreset
import com.cyl.search.CYLSearchBarView
import com.cyl.search.CYLSearchBarViewDelegate

// [EN] The views of the Test panel: the cards, their status tag, the detail view and the result columns (split from CYLExampleTestPanel.kt, review of #61).
// [CN] 测试面板的视图：卡片、状态标签、详情页与结果列（从 CYLExampleTestPanel.kt 拆出，#61 评审）。

internal fun CYLExampleTestPanel.str(id: Int, vararg args: Any): String = context.getString(id, *args)

internal fun CYLExampleTestPanel.dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()

internal val CYLExampleTestPanel.ink: Int get() = if (night) 0xFFE8EAED.toInt() else 0xFF1B1F23.toInt()
internal val CYLExampleTestPanel.good: Int get() = if (night) 0xFF81C784.toInt() else 0xFF2E7D32.toInt()
internal val CYLExampleTestPanel.bad: Int get() = if (night) 0xFFEF9A9A.toInt() else 0xFFC62828.toInt()
internal val CYLExampleTestPanel.dim: Int get() = if (night) 0xFFB0B7BD.toInt() else 0xFF5F6B73.toInt()

internal fun CYLExampleTestPanel.rounded(fill: Int, stroke: Int?, radius: Int) = GradientDrawable().apply {
    setColor(fill)
    cornerRadius = dp(radius).toFloat()
    if (stroke != null) setStroke(dp(1), stroke)
}

internal fun CYLExampleTestPanel.text(value: String, size: Float, color: Int? = null, bold: Boolean = false) = TextView(context).apply {
    text = value
    textSize = size
    setTextColor(color ?: ink)
    if (bold) typeface = Typeface.DEFAULT_BOLD
}

/** [EN] A button; with a [lock] group it is disabled while a run is going. [CN] 按钮；指定 [lock] 分组时，运行期间禁用。 */
internal fun CYLExampleTestPanel.button(label: String, primary: Boolean, lock: String? = "detail", action: () -> Unit) = Button(context).apply {
    text = label
    isAllCaps = false
    if (primary) typeface = Typeface.DEFAULT_BOLD
    setOnClickListener { action() }
    if (lock != null) locks.add(lock) { isEnabled = it }
}

/**
 * [EN] The example's tag list with CVCM's own plain section style and no header: a row of tags without the board, for tags inside a card.
 * [CN] 示例的标签列表，使用 CVCM 自带的 plain 分组样式且无标题：只有一行标签、没有底板，用于卡片内的标签。
 */
internal fun CYLExampleTestPanel.compactTagList(): CYLTagListView = cylExampleTagList(context).apply {
    // [EN] Only the structure (no section header); the look is CVCM's default, set nowhere here (rule 18, review of #61). [CN] 只改结构（无分组标题）；外观用 CVCM 默认值，这里不设置（规则 18，#61 评审）。
    showsSectionHeaders = false
}

internal fun CYLExampleTestPanel.section(title: String) = text(title, 15f, bold = true).apply { setPadding(dp(16), dp(16), dp(16), dp(6)) }

/** [EN] Updates every chip and the summary strip from [statuses]. [CN] 按 [statuses] 更新所有状态标签与顶部汇总条。 */
internal fun CYLExampleTestPanel.refresh() {
    chips.forEach { (id, tag) -> tag.set(statuses.getValue(id)) }
    summaryText.text = CYLPanelLogic.summaryLine(statuses.values)
    detailCard?.let { showDetail(it) }
}

internal fun CYLExampleTestPanel.card(card: CYLPanelCard): View = LinearLayout(context).apply {
    orientation = LinearLayout.VERTICAL
    background = rounded(if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt(), if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt(), 14)
    setPadding(dp(14), dp(12), dp(14), dp(12))
    addView(text(card.title.pick(language), 15f, bold = true))
    addView(text(card.summary.pick(language), 13f, dim).apply { setPadding(0, dp(4), 0, 0); maxLines = 3; ellipsize = android.text.TextUtils.TruncateAt.END })
    addView(StatusTag(this@card, statuses.getValue(card.id)).also { chips[card.id] = it }.view, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(4) })
    isClickable = true
    setOnClickListener { showDetail(card) }
}

/** [EN] The detail view of one scenario replaces the list. [CN] 一个场景的详情页替换列表。 */
internal fun CYLExampleTestPanel.showDetail(card: CYLPanelCard) {
    // [EN] A refresh after a run rebuilds the view; what the person typed in the field stays. [CN] 运行后的刷新会重建视图；使用者在输入框中填的内容保留。
    val typed = if (card === detailCard) detailField?.text else null
    detailCard = card
    listBody.visibility = View.GONE
    detailBody.visibility = View.VISIBLE
    detailBody.removeAllViews()
    locks.clear("detail")
    detailField = null
    val pad = dp(16)
    detailBody.addView(button(str(R.string.cyl_panel_back), false, lock = null) { closeDetail() }, LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply { setMargins(dp(8), dp(4), 0, 0) })
    detailBody.addView(text(card.title.pick(language), 18f, bold = true).apply { setPadding(pad, dp(4), pad, 0) })
    detailBody.addView(StatusTag(this, statuses.getValue(card.id)).also { chips[card.id] = it }.view, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
    fun block(title: String, body: CYLPanelText) {
        val value = body.pick(language)
        if (value.isBlank()) return
        detailBody.addView(text(title, 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, dp(2)) })
        detailBody.addView(text(value, 15f).apply { setPadding(pad, 0, pad, 0) })
    }
    if (card.manual && !card.notPorted) {
        // [EN] A manual case is a checklist: do this, then look for that. [CN] 手动用例是清单：先做这些，再看那些。
        fun checklist(title: String, body: CYLPanelText) {
            detailBody.addView(text(title, 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, dp(2)) })
            sentences(body.pick(language)).forEach { detailBody.addView(text("\u2610  $it", 15f).apply { setPadding(pad, dp(2), pad, dp(2)) }) }
        }
        checklist(str(R.string.cyl_panel_do), card.situation)
        checklist(str(R.string.cyl_panel_you_should_see), card.expect)
        block(str(R.string.cyl_panel_what_it_proves), card.proves)
    } else {
        block(str(R.string.cyl_panel_what_happens), card.situation)
        block(str(R.string.cyl_panel_what_you_should_see), card.expect)
        block(str(R.string.cyl_panel_what_it_proves), card.proves)
    }
    card.automatedBy?.let {
        // [EN] This case needs two addresses with the first dead; the phone page cannot show that, the JVM test does. [CN] 该用例需要两个地址且第一个已失效；手机上的页面无法体现，由 JVM 测试覆盖。
        detailBody.addView(text(str(R.string.cyl_panel_jvm_test, it), 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, 0) })
        return
    }
    if (card.notPorted) {
        detailBody.addView(text(str(R.string.cyl_panel_not_ported), 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, 0) })
        return
    }
    if (card.manual) {
        val row = LinearLayout(context).apply { setPadding(pad, dp(14), pad, 0) }
        row.addView(button(str(R.string.cyl_panel_saw_it), true) { statuses[card.id] = CYLPanelStatus.Passed; refresh() }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        row.addView(button(str(R.string.cyl_panel_did_not), false) { statuses[card.id] = CYLPanelStatus.Failed; refresh() }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f).apply { marginStart = dp(8) })
        detailBody.addView(row)
        return
    }
    if (card.scenario.todo != null) {
        detailBody.addView(text(str(R.string.cyl_panel_cannot_run, card.scenario.todo.orEmpty()), 13f, dim).apply { setPadding(pad, dp(14), pad, 0) })
        return
    }
    // [EN] The switches this scenario uses, as the library's on / off tags (read only: a tap does not change them). [CN] 场景用到的开关，用库的开 / 关标签显示（只读：点击不会改变）。
    val usedAll = (card.scenario.runWith + listOfNotNull(card.compareSwitch)).distinct().mapNotNull { id -> toggles.firstOrNull { it.id == id } }
    // [EN] A switch this platform cannot serve is not shown as on: it is listed below as not available. [CN] 本平台无法提供的开关不显示为开启，而是在下面列为不可用。
    val used = usedAll.filter { it.unavailable == null }
    val unavailable = usedAll.filter { it.unavailable != null }
    detailBody.addView(text(str(R.string.cyl_panel_switches_used), 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, 0) })
    if (used.isEmpty()) detailBody.addView(text(str(R.string.cyl_panel_no_switch), 14f).apply { setPadding(pad, dp(4), pad, 0) })
    else detailBody.addView(readOnlyTags(used.map { it.title }, used.indices.filter { used[it].id in card.scenario.runWith }), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
    if (unavailable.isNotEmpty()) detailBody.addView(text(str(R.string.cyl_panel_unavailable, unavailable.joinToString { it.title }), 12f, dim).apply { setPadding(pad, dp(4), pad, 0) })
    card.compareSwitch?.let { id -> detailBody.addView(text(str(R.string.cyl_panel_compare_off, toggles.firstOrNull { it.id == id }?.title ?: id), 13f, dim).apply { setPadding(pad, dp(4), pad, 0) }) }
    if (hasField(card)) {
        // [EN] The mapping (or the IP of the URL) is typed in the example's CYLSearch field, prefilled from the file; keep `<real IP>` until you type yours. [CN] 映射（或 URL 中的 IP）填在示例的 CYLSearch 输入框，预填文件中的值；填入你自己的 IP 之前保留 `<real IP>`。
        detailBody.addView(text(str(if (card.scenario.mapping.isNotEmpty()) R.string.cyl_panel_host_mapping else R.string.cyl_panel_ip_for_url), 13f, dim, bold = true).apply { setPadding(pad, dp(14), pad, dp(2)) })
        val field = CYLSearchBarView(context).apply {
            applyPreset(CYLSearchBarPreset.NavigationField)
            text = typed ?: defaultFieldText(card)
            placeholder = "host=ip"
            delegate = object : CYLSearchBarViewDelegate {
                override fun searchBarViewShouldBeginEditing(searchBarView: CYLSearchBarView): Boolean = !busy
            }
        }
        locks.add("detail") { if (!it) field.hideKeyboard() }
        detailField = field
        detailBody.addView(field, LinearLayout.LayoutParams(MATCH_PARENT, dp(48)).apply { setMargins(dp(8), dp(2), dp(8), dp(4)) })
    }
    val row = LinearLayout(context).apply { setPadding(pad, dp(14), pad, 0) }
    row.addView(button(str(R.string.cyl_panel_run), card.compareSwitch == null) { startRun(card, false) }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
    if (card.compareSwitch != null) row.addView(button(str(R.string.cyl_panel_compare), true) { startRun(card, true) }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 2f).apply { marginStart = dp(8) })
    detailBody.addView(row)
    outcomes[card.id]?.let { detailBody.addView(outcomeView(it)) }
}

internal fun CYLExampleTestPanel.startRun(card: CYLPanelCard, compare: Boolean) {
    if (busy) return
    setBusy(true)
    val running = str(if (compare) R.string.cyl_panel_running_compare else R.string.cyl_panel_running, card.title.pick(language))
    message(running)
    // [EN] Only this run's own "Running" line is cleared; a problem message stays. [CN] 只清除本次运行的“运行中”提示；问题提示保留。
    val finished = { setBusy(false); if (status.text.toString() == running) message(""); refresh() }
    if (compare) runCompare(card, finished) else runOnce(card, finished)
}

internal fun CYLExampleTestPanel.closeDetail() {
    detailCard = null
    detailField = null
    detailBody.visibility = View.GONE
    listBody.visibility = View.VISIBLE
    chips.clear()
    buildCardChips()
    refresh()
}

/** [EN] Sentences of a text, one per line of a checklist. [CN] 把文字拆成句子，清单每行一句。 */
internal fun CYLExampleTestPanel.sentences(value: String): List<String> = value.split(Regex("(?<=[。！？])|(?<=[.!?])\\s+")).map { it.trim() }.filter { it.isNotEmpty() }

/** [EN] CVCM tags that show a state and cannot be changed: a tap puts the selection back. [CN] 只显示状态、不可更改的 CVCM 标签：点击后选中状态会被恢复。 */
internal fun CYLExampleTestPanel.readOnlyTags(titles: List<String>, on: List<Int>): View {
    val wanted = on.map { CYLIndexPath(it, 0) }
    return compactTagList().apply {
        selectionMode = CYLMenuSelectionMode.CYLMenuSelectionModeMultiple
        menuDataSource = object : CYLMenuDataSource {
            override fun numberOfSectionsInMenu() = 1
            override fun menuNumberOfItemsInSection(section: Int) = titles.size
            override fun menuTitleForSection(section: Int) = ""
            override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = titles[indexPath.item]
        }
        menuDelegate = object : CYLMenuDelegate {
            override fun menuDidChangeSelectedItems(menu: Any, indexPaths: List<CYLIndexPath>) {
                if (indexPaths.toSet() != wanted.toSet()) post { selectedIndexPaths = wanted }
            }
        }
        reloadMenuData()
        selectedIndexPaths = wanted
    }
}

/** [EN] A result: one summary line and one column per run, a tick or a cross per check with the value found. [CN] 一个结果：一行总结，每次运行一列，每项检查一个对勾或叉号及找到的值。 */
internal fun CYLExampleTestPanel.outcomeView(outcome: CYLPanelOutcome): View = LinearLayout(context).apply {
    orientation = LinearLayout.VERTICAL
    setPadding(dp(16), dp(16), dp(16), dp(24))
    addView(text(outcome.summary, 16f, if (outcome.good == true) good else if (outcome.good == false) bad else null, bold = true))
    val columns = LinearLayout(context).apply { setPadding(0, dp(10), 0, 0) }
    outcome.columns.forEachIndexed { index, (header, run) ->
        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            background = rounded(if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt(), if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt(), 12)
            setPadding(dp(10), dp(8), dp(10), dp(8))
        }
        column.addView(text("$header  ${run.score}", 14f, bold = true))
        run.rows.forEach { row ->
            val line = LinearLayout(context).apply { setPadding(0, dp(6), 0, 0) }
            line.addView(text(if (row.ok) "\u2713" else "\u2717", 16f, if (row.ok) good else bad, bold = true), LinearLayout.LayoutParams(dp(22), WRAP_CONTENT))
            val words = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
            words.addView(text(row.label, 13f))
            if (row.value.isNotEmpty()) words.addView(text(row.value, 11f, dim).apply { maxLines = 2; ellipsize = android.text.TextUtils.TruncateAt.END })
            line.addView(words, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
            column.addView(line)
        }
        run.notes.forEach { column.addView(text(it, 11f, dim).apply { setPadding(0, dp(6), 0, 0) }) }
        columns.addView(column, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f).apply { if (index > 0) marginStart = dp(8) })
    }
    addView(columns)
}

internal fun CYLExampleTestPanel.buildCardChips() {
    listBody.removeAllViews()
    locks.clear("list")
    locks.clear("showcase")
    listBody.addView(section(str(R.string.cyl_panel_showcase, showcase.demos.size)))
    listBody.addView(showcase.view())
    listBody.addView(summaryStrip())
    listOf("Real page" to str(R.string.cyl_panel_real_pages), "Local server" to str(R.string.cyl_panel_local_server), "DNS pollution" to str(R.string.cyl_panel_dns_cases)).forEach { (group, title) ->
        val inGroup = cards.filter { it.group == group }
        listBody.addView(section("$title (${inGroup.size})"))
        inGroup.forEach { listBody.addView(card(it), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { setMargins(dp(12), dp(4), dp(12), dp(4)) }) }
    }
    listBody.addView(section(str(R.string.cyl_panel_switches)))
    listBody.addView(switchBlock)
}

internal fun CYLExampleTestPanel.summaryStrip(): View = LinearLayout(context).apply {
    gravity = Gravity.CENTER_VERTICAL
    background = rounded(if (night) 0xFF1E2226.toInt() else 0xFFFFFFFF.toInt(), if (night) 0xFF3A4046.toInt() else 0xFFD0D5DA.toInt(), 14)
    setPadding(dp(14), dp(8), dp(8), dp(8))
    layoutParams = LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { setMargins(dp(12), dp(12), dp(12), dp(4)) }
    summaryText = text(CYLPanelLogic.summaryLine(statuses.values), 14f, bold = true)
    addView(summaryText, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
    addView(button(str(R.string.cyl_panel_run_all), true, lock = "list") { runAll() })
}

/**
 * [EN] The status of a scenario is one CVCM tag (rule 16: a state is a tag, never a chip of my own); its title carries the tick or the cross.
 * [CN] 场景的状态是一个 CVCM 标签（规则 16：状态就是标签，不自己画 chip）；标题带对勾或叉号。
 */
internal class StatusTag(panel: CYLExampleTestPanel, var status: CYLPanelStatus) {
    fun title() = when (status) { CYLPanelStatus.Passed -> "✓ ${status.label}"; CYLPanelStatus.Failed -> "✗ ${status.label}"; else -> status.label }
    val view: CYLTagListView = panel.compactTagList().apply {
        menuDataSource = object : CYLMenuDataSource {
            override fun numberOfSectionsInMenu() = 1
            override fun menuNumberOfItemsInSection(section: Int) = 1
            override fun menuTitleForSection(section: Int) = ""
            override fun menuTitleForItemAtIndexPath(indexPath: CYLIndexPath) = title()
        }
        reloadMenuData()
    }
    fun set(value: CYLPanelStatus) { if (value != status) { status = value; view.reloadMenuData() } }
}
