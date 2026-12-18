// Apply the saved palette before the stylesheet loads.
(() => {
  const root = document.documentElement;
  let button;

  function apply(light) {
    root.classList.toggle("light-theme", light);
    if (button) {
      button.setAttribute("aria-label", light ? "Switch to dark theme" : "Switch to light theme");
    }
  }

  function restore() {
    try {
      apply(localStorage.getItem("theme") === "light");
    } catch {
      // Keep the current page usable when the browser blocks storage.
      apply(root.classList.contains("light-theme"));
    }
  }

  restore();
  window.addEventListener("pageshow", restore);
  window.addEventListener("storage", event => {
    if (event.key === "theme" || event.key === null) restore();
  });

  document.addEventListener("DOMContentLoaded", () => {
    button = document.getElementById("theme-toggle");
    restore();
    button.hidden = false;
    button.addEventListener("click", () => {
      const light = !root.classList.contains("light-theme");
      apply(light);
      try {
        localStorage.setItem("theme", light ? "light" : "dark");
      } catch {
        // The selection still applies to this page.
      }
    });
  });
})();
