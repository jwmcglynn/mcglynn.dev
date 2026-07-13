(() => {
  const root = document.getElementById("main-content");
  if (!root || typeof renderMathInElement !== "function") return;

  renderMathInElement(root, {
    delimiters: [
      { left: "\\[", right: "\\]", display: true },
      { left: "\\(", right: "\\)", display: false },
    ],
    throwOnError: false,
    strict: "warn",
    trust: false,
  });
})();
