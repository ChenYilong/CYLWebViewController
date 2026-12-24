// [EN] A page that came from a form POST is loaded again (reload, Back): the form is only sent again when the user says so. Plain TypeScript, so
//      `node --test` runs it; the dialog is in `CYLWebView.ets`.
// [CN] 由表单 POST 得到的页面被再次加载（刷新、后退）时，只有用户同意才重新发送表单。纯 TypeScript，可用 `node --test` 运行；对话框在 `CYLWebView.ets`。

/**
 * [EN] Asks `confirm` and answers the web view once: `resend` on true, else `cancel` and then `cancelled`. A `confirm` that throws or rejects is a no.
 * [CN] 调用 `confirm` 并应答一次：true 时 `resend`，否则 `cancel` 后调用 `cancelled`。`confirm` 抛出异常或拒绝视为否。
 */
export function cylAnswerResubmission(confirm: () => Promise<boolean>, resend: () => void, cancel: () => void, cancelled: () => void): void {
  const no = (): void => {
    cancel();
    cancelled();
  };
  let asked: Promise<boolean>;
  try {
    asked = confirm();
  } catch (error) {
    no();
    return;
  }
  asked.then((yes: boolean): void => {
    if (yes) {
      resend();
    } else {
      no();
    }
  }, no);
}
