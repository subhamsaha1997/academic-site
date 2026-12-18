// The encoder stays at LEO while the reader varies the MEO transmission rate.
(() => {
  const plot = document.getElementById("satellite-roofline");
  const byId = id => plot.querySelector("#" + id);
  const rate = byId("meo-rate");
  const points = byId("roof-points").querySelectorAll("circle");
  const downlink = 2 * 12;
  const geo = 15 * 4;
  const sessions = 2 * 36;
  const x = reuse => 40 + 68 * reuse;
  const y = users => 204 - 32 * users / 12;

  function update() {
    const meo = Number(rate.value) * 2;
    const height = Math.min(meo, geo, sessions);
    const knee = height / downlink;
    const bottleneck = [meo === height && "MEO", geo === height && "GEO",
                        sessions === height && "Sessions"].filter(Boolean).join(" + ");
    const users = [1, 2, 6].map(g => Math.min(downlink * g, height));
    const [unicast, multicast, coded] = users;
    const packets = rate.value + " packets/s";
    byId("rate-label").textContent = packets;
    rate.setAttribute("aria-valuetext", packets);
    byId("roof-line").setAttribute("d", `M${x(0)} ${y(0)}L${x(knee)} ${y(height)}H${x(6)}`);
    byId("roof-drop").setAttribute("d", `M${x(knee)} ${y(height)}V${y(0)}`);
    byId("roof-bend").setAttribute("cx", x(knee));
    byId("roof-bend").setAttribute("cy", y(height));
    points.forEach((point, i) => point.setAttribute("cy", y(users[i])));
    byId("roof-unicast").setAttribute("y", y(unicast) - 18);
    byId("roof-multicast").setAttribute("y", y(multicast) + 22);
    byId("roof-xor").setAttribute("y", y(coded) - 14);
    byId("roof-limit").setAttribute("y", y(height) - 14);
    byId("roof-limit").textContent = `${bottleneck} · ${height}`;
    byId("roof-desc").textContent =
      `At ${rate.value} relay packets per second, the ceiling rises by ${downlink} users per unit of reuse and levels off at ${height} users at a reuse of ${knee}. Unicast serves ${unicast} users, multicast ${multicast} and XOR ${coded}.`;

    let reason = "Multicast and XOR are both on the flat part.";
    if (knee === 2) reason = "Multicast sits at the bend. XOR saves airtime but serves the same users.";
    if (knee > 2) reason = `Multicast is on the slope. XOR reaches the plateau and serves ${coded - multicast} more users.`;
    byId("roof-gain").textContent = `Unicast ${unicast} · Multicast ${multicast} · XOR ${coded}`;
    byId("roof-reason").textContent = `The curve flattens at ${knee} ${knee === 1 ? "request" : "requests"} per transmission. ${reason}`;
  }

  rate.addEventListener("input", update);
  update();
  plot.querySelector(".roof-control").hidden = false;
})();
