// Apply the preference before the first paint, including on nested notes.
(() => {
  const root = document.documentElement;
  function setLight(light) {
    root.classList.toggle("light-theme", light);
    const button = document.getElementById("theme-toggle");
    if (button) {
      button.hidden = false;
      button.textContent = light ? "☾" : "☀︎";
      button.setAttribute("aria-label", light ? "Switch to dark theme" : "Switch to light theme");
    }
  }
  function restore() {
    try {
      setLight(localStorage.getItem("theme") === "light");
    } catch {
      setLight(root.classList.contains("light-theme"));
    }
  }

  restore();
  window.addEventListener("pageshow", restore);
  window.addEventListener("DOMContentLoaded", () => {
    restore();
    document.getElementById("theme-toggle").addEventListener("click", () => {
      const light = !root.classList.contains("light-theme");
      setLight(light);
      try {
        localStorage.setItem("theme", light ? "light" : "dark");
      } catch {
        // The toggle still works when the browser disallows storage.
      }
    });

    const links = [...document.querySelectorAll('.side-nav a[href^="#"]')];
    if (!links.length) return;
    const sections = links.map(link => document.querySelector(link.hash));
    function highlight() {
      let current = 0;
      sections.forEach((section, i) => {
        if (section.getBoundingClientRect().top <= 80) current = i;
      });
      if (window.scrollY + window.innerHeight >= root.scrollHeight - 2) {
        current = links.length - 1;
      }
      links.forEach((link, i) => {
        if (i === current) link.setAttribute("aria-current", "location");
        else link.removeAttribute("aria-current");
      });
    }
    highlight();
    window.addEventListener("scroll", highlight, { passive: true });
    window.addEventListener("resize", highlight);
    document.addEventListener("toggle", highlight, true);
  });
})();
