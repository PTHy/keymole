(() => {
  const demo = document.querySelector("[data-demo]");
  if (!demo) return;
  const scenes = [...demo.querySelectorAll(".demo-scene")];
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  const translations = { ko: {
    saved: "저장됨", label: "OpenAI API key", labelOptional: "이름표 · 선택", labelSaved: "저장됨", stored: "Keychain에 저장됨",
    input: "시크릿 입력 후 저장", copied: "참조 프롬프트 복사됨",
    copy: "참조 프롬프트 복사", prompt: "이 참조 키로 API 설정을 해 주세요.",
    delivered: "참조 키와 지침 전달됨", waiting: "인증 대기",
    reviewing: "명령과 경로 확인", approved: "사용 승인됨", file: "실제 값 · 예시에서는 가림",
    fileNote: "파일에는 평문이 남습니다.", resolving: "Keychain에서 값 가져오는 중", applied: ".env에 적용됨"
  }, en: {
    saved: "Saved", label: "OpenAI API key", labelOptional: "Label · optional", labelSaved: "Saved", stored: "Stored in Keychain",
    input: "Enter and save a secret", copied: "Reference prompt copied",
    copy: "Copy the reference prompt", prompt: "Set up the API using this reference key.",
    delivered: "Reference and instructions sent", waiting: "Waiting for authentication",
    reviewing: "Review command and path", approved: "Use approved", file: "Real value · concealed in this example",
    fileNote: "Plaintext remains in the file.", resolving: "Reading the value from Keychain", applied: "Applied to .env"
  }, ja: {
    saved: "保存済み", label: "OpenAI API key", labelOptional: "ラベル・任意", labelSaved: "保存済み", stored: "Keychainに保存済み",
    input: "シークレットを入力して保存", copied: "参照プロンプトをコピー済み",
    copy: "参照プロンプトをコピー", prompt: "この参照キーでAPIを設定してください。",
    delivered: "参照キーと使用手順を送信済み", waiting: "認証待ち",
    reviewing: "コマンドとパスを確認", approved: "使用を承認済み", file: "実際の値（この例では非表示）",
    fileNote: "ファイルには平文で残ります。", resolving: "Keychainから値を取得中", applied: ".envに適用済み"
  }, "zh-Hans": {
    saved: "已保存", label: "OpenAI API key", labelOptional: "标签 · 可选", labelSaved: "已保存", stored: "已保存到 Keychain",
    input: "输入机密信息并保存", copied: "已复制引用提示词",
    copy: "复制引用提示词", prompt: "请使用此引用标识配置 API。",
    delivered: "已发送引用标识和使用说明", waiting: "等待认证",
    reviewing: "确认命令和路径", approved: "已授权使用", file: "实际值（本示例中隐藏）",
    fileNote: "文件中会保留明文。", resolving: "正在从 Keychain 读取值", applied: "已写入 .env"
  } };
  const text = translations[document.documentElement.lang] || translations.en;
  const speed = 1.5;
  const duration = [5600, 6000, 4400, 4400].map(value => value / speed);
  const total = duration.reduce((sum, value) => sum + value, 0);
  const reference = "OPENAI_API_KEY=km_demo_7F2A";
  const command = "keymole apply .env";
  const check = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m5 12 4 4 10-10"/></svg>';
  const saveIcon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3v12m-4-4 4 4 4-4M5 10H3v11h18V10h-2"/></svg>';
  const copyIcon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 4h16v12h-7l-6 4v-4H4zM8 8h8m-8 4h5"/></svg>';
  let elapsed = 0;
  let previous = 0;
  let frame = 0;
  let visible = false;
  let current = -1;

  function put(root, selector, value) {
    const element = root.querySelector(selector);
    if (element && element.textContent !== value) element.textContent = value;
  }
  function type(value, time, start, length) {
    const letters = Array.from(value);
    const progress = Math.max(0, Math.min(1, (time - start) / length));
    return letters.slice(0, Math.floor(progress * letters.length)).join("");
  }
  function caret(root, selector, active) {
    root.querySelector(selector)?.classList.toggle("is-off", !active);
  }
  function renderSave(time) {
    const root = scenes[0];
    const saved = time >= 2900;
    const typing = type("••••••••••••••••••", time, 350, 1850);
    put(root, "[data-secret]", saved ? text.saved : typing);
    root.querySelector("[data-secret]").classList.toggle("masked", !saved);
    caret(root, "[data-secret-caret]", !saved && time < 2300);
    put(root, "[data-label]", saved ? type(text.label, time, 3300, 900) : "");
    put(root, ".label-row small", saved ? text.labelSaved : text.labelOptional);
    put(root, "[data-caption]", time >= 5100 ? text.copied : saved ? text.stored : text.input);
    root.querySelector(".demo-icon").classList.toggle("is-pressed", (time >= 2600 && time < 2900) || (time >= 4800 && time < 5100));
    root.querySelector(".demo-icon").classList.toggle("is-done", saved);
    const action = root.querySelector(".demo-icon");
    const state = time < 2900 ? "save" : time < 3400 || time >= 5100 ? "check" : "copy";
    if (action.dataset.state !== state) {
      action.innerHTML = state === "save" ? saveIcon : state === "check" ? check : copyIcon;
      action.dataset.state = state;
    }
  }
  function renderShare(time) {
    const root = scenes[1];
    const pasted = time >= 1750;
    root.querySelector(".main-paste").classList.toggle("is-visible", time >= 1200);
    root.querySelector(".main-paste").classList.toggle("is-pressed", time >= 1350 && time < 1750);
    root.querySelector(".chat-bubble").classList.toggle("is-pasted", pasted);
    put(root, "[data-prompt]", pasted ? text.prompt : "");
    put(root, "[data-reference]", pasted ? reference : "");
    caret(root, "[data-chat-caret]", pasted && time < 2700);
    put(root, "[data-chat-status]", time >= 2200 ? text.delivered : "");
  }
  function renderApprove(time) {
    const root = scenes[2];
    const approved = time >= 2700;
    root.querySelector(".approval-panel").classList.toggle("is-authenticating", time >= 700 && !approved);
    root.querySelector(".approval-panel").classList.toggle("is-approved", approved);
    put(root, "[data-auth]", approved ? text.approved : time >= 1200 ? text.reviewing : text.waiting);
    const statusIcon = root.querySelector("[data-auth-icon]");
    const mark = approved ? "check" : "waiting";
    if (statusIcon.dataset.mark !== mark) {
      statusIcon.innerHTML = approved ? check : "";
      statusIcon.dataset.mark = mark;
    }
  }
  function renderApply(time) {
    const root = scenes[3];
    const applied = time >= 1950;
    root.classList.toggle("is-applied", applied);
    root.classList.toggle("is-replacing", time >= 1550 && !applied);
    put(root, "[data-command]", type(command, time, 150, 950));
    caret(root, "[data-command-caret]", time < 1100);
    put(root, "[data-file-value]", applied ? text.file : "km_demo_7F2A");
    put(root, "[data-file-note]", applied ? text.fileNote : "");
    put(root, "[data-apply-status]", applied ? text.applied : text.resolving);
  }
  const renders = [renderSave, renderShare, renderApprove, renderApply];

  function render() {
    let time = elapsed % total;
    let index = 0;
    while (time >= duration[index] && index < duration.length - 1) time -= duration[index++];
    if (current !== index) {
      scenes.forEach((scene, number) => scene.classList.toggle("is-active", number === index));
      current = index;
    }
    renders[index](time * speed);
  }
  function tick(now) {
    frame = 0;
    if (!visible || document.hidden || reduced.matches) { previous = 0; return; }
    if (previous) elapsed += Math.min(now - previous, 100);
    previous = now;
    render();
    frame = requestAnimationFrame(tick);
  }
  function resume() {
    previous = 0;
    if (!frame && visible && !document.hidden && !reduced.matches) frame = requestAnimationFrame(tick);
  }
  function setMotion() {
    cancelAnimationFrame(frame);
    frame = 0;
    previous = 0;
    demo.classList.toggle("demo-ready", !reduced.matches);
    if (reduced.matches) renders.forEach((draw, number) => draw(duration[number] * speed - 1));
    else { elapsed = 0; current = -1; render(); resume(); }
  }
  new IntersectionObserver(entries => {
    visible = entries[0].isIntersecting;
    if (visible) resume();
    else { cancelAnimationFrame(frame); frame = 0; previous = 0; }
  }, { threshold: .08 }).observe(demo);
  document.addEventListener("visibilitychange", resume);
  reduced.addEventListener("change", setMotion);
  setMotion();

  document.querySelectorAll(".flow-art").forEach(figure => {
    let onScreen = false;
    function update() {
      figure.classList.toggle("is-running", onScreen && !document.hidden && !reduced.matches);
    }
    new IntersectionObserver(entries => {
      onScreen = entries[0].isIntersecting;
      update();
    }, { threshold: .1 }).observe(figure);
    document.addEventListener("visibilitychange", update);
    reduced.addEventListener("change", update);
  });
})();
