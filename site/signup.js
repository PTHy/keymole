(() => {
  const action = window.keymoleSite?.action?.trim();
  if (!action) return;

  let endpoint;
  try {
    endpoint = new URL(action);
  } catch {
    return;
  }
  if (endpoint.protocol !== "https:" || endpoint.username || endpoint.password) return;

  const signup = document.getElementById("signup");
  const form = document.createElement("form");
  form.method = "post";
  form.action = endpoint.href;
  form.append(...signup.childNodes);
  signup.replaceWith(form);
  form.elements.email.disabled = false;
  const button = form.querySelector("button");
  button.type = "submit";
  button.disabled = false;
  document.getElementById("status").textContent = document.documentElement.lang === "ko"
    ? "이메일로 Keymole 출시 소식을 받아보세요."
    : "Get Keymole release updates by email.";
})();
