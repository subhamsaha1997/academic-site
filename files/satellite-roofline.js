// Only the MEO packet budget varies. Each batch serves twelve users.
(() => {
  const plot = document.getElementById("satellite-roofline");
  const rate = plot.querySelector("#meo-rate");
  const points = plot.querySelectorAll("circle");
  const limit = plot.querySelector("#roof-limit");
  const reuse = [1, 2, 6];
  const leo = 24;
  const geoLimit = 15 * 4;
  const sessions = 2 * 36;
  // SVG coordinates for the axes in the static version of the figure.
  const x = intensity => 42 + 62 * intensity;
  const y = users => 184 - 2 * users;

  function update() {
    const meoLimit = Number(rate.value) * 2;
    const cap = Math.min(meoLimit, geoLimit, sessions);
    const knee = cap / leo;
    const layers = [meoLimit === cap && "MEO", geoLimit === cap && "GEO",
                    sessions === cap && "Sessions"].filter(Boolean);
    const users = reuse.map(g => Math.min(leo * g, cap));

    plot.querySelector("#rate-label").textContent = rate.value;
    const line = `M${x(0)} ${y(0)}L${x(knee)} ${y(cap)}H${x(6)}`;
    plot.querySelector("#roof-line").setAttribute("d", line);
    points.forEach((point, i) => point.setAttribute("cy", y(users[i])));
    limit.setAttribute("y", y(cap) - 12);
    limit.textContent = `${layers.join(" + ")} · ${cap}`;
    plot.querySelector("#roof-desc").textContent =
      `The ceiling rises by ${leo} users per unit of reuse until it reaches ${cap} users at a reuse of ${knee}. It then stays flat.`;
    plot.querySelector("#roof-results").textContent =
      `Unicast ${users[0]} · Multicast ${users[1]} · XOR ${users[2]}`;
  }

  rate.addEventListener("input", update);
  update();
  plot.querySelector(".roof-control").hidden = false;
})();
