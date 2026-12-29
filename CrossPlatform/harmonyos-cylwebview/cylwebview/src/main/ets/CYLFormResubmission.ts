// [EN] A page that came from a form POST is reloaded: the form is only sent again when the user says so. Plain TypeScript, so
//      `node --test` runs it; the dialog is in `CYLWebView.ets`.
// [CN] 由表单 POST 得到的页面被刷新时，只有用户同意才重新发送表单。纯 TypeScript，可用 `node --test` 运行；对话框在 `CYLWebView.ets`。

/**
 * [EN] Asks `confirm` and answers the web view once: `resend` on true, else `cancel` and then `cancelled`. A `confirm` that throws or rejects is a no.
 *      Once `gone` is true (the web view was removed, and the handler's native side with it) nothing is called any more.
 * [CN] 调用 `confirm` 并应答一次：true 时 `resend`，否则 `cancel` 后调用 `cancelled`。`confirm` 抛出异常或拒绝视为否。
 *      `gone` 为 true（web view 已移除，handler 的原生部分随之释放）之后不再调用任何内容。
 */
export function cylAnswerResubmission(confirm: () => Promise<boolean>, resend: () => void, cancel: () => void, cancelled: () => void,
  gone: () => boolean = (): boolean => false): void {
  let settled: boolean = false;
  const no = (): void => {
    if (settled || gone()) {
      return;
    }
    settled = true;
    try {
      cancel();
    } catch (error) {
      console.warn('CYLWebView: cancelling a form resubmission failed: ' + (error as Error).message);
    } finally {
      cancelled();
    }
  };
  let asked: Promise<boolean>;
  try {
    asked = confirm();
  } catch (error) {
    no();
    return;
  }
  asked.then((yes: boolean): void => {
    if (!yes) {
      no();
    } else if (!settled && !gone()) {
      settled = true;
      resend();
    }
  }, no);
}
