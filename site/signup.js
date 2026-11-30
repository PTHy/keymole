(() => {
  const korean = document.documentElement.lang === "ko";
  const copy = document.getElementById("copy");
  const result = document.getElementById("copy-result");
  copy.hidden = false;
  copy.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(document.getElementById("commands").textContent);
      result.textContent = korean ? "복사했습니다." : "Commands copied.";
    } catch {
      result.textContent = korean
        ? "복사할 수 없습니다. 위 명령을 선택해 직접 복사하세요."
        : "Clipboard unavailable. Select the commands above and copy them manually.";
    }
  });

  const action = window.keymoleSite?.action;
  if (typeof action !== "string") return;
  let endpoint;
  try {
    endpoint = new URL(action);
  } catch {
    return;
  }
  if (endpoint.protocol !== "https:" || endpoint.username || endpoint.password) return;

  const form = document.getElementById("signup");
  form.action = endpoint.href;
  form.hidden = false;
})();
