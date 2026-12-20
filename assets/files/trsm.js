(() => {
  const map = document.querySelector("#trsm-threads");
  const solve = document.querySelector("#trsm-solve");
  const race = document.querySelector("#trsm-race");
  const banks = document.querySelector("#trsm-banks");
  if (!map || !solve || !race || !banks) return;

  const slider = map.querySelector("input");
  const grids = map.querySelectorAll("svg");
  const counts = map.querySelectorAll("b");
  function showThreads() {
    const i = Number(slider.value);
    const n = 31 - i;
    map.querySelector("output").value = i;
    map.querySelector("#trsm-one").setAttribute("width", 10 * n);
    const many = map.querySelector("#trsm-many");
    many.setAttribute("x", 10 * (i + 1));
    many.setAttribute("width", 10 * n);
    [n, n * 32].forEach((count, k) => {
      const summary = count + (count === 1 ? " thread" : " threads");
      counts[k].textContent = summary;
      grids[k].setAttribute("aria-label", "Pivot " + i + ", " + summary + " doing subtraction.");
    });
  }
  slider.addEventListener("input", showThreads);
  showThreads();
  map.querySelector(".pivot-control").hidden = false;

  const matrix = solve.querySelector(".trsm-math");
  const cells = [...matrix.querySelectorAll("span, i")];
  const [prev, next] = solve.querySelectorAll("button");
  // Cell order is the nine matrix entries followed by x, then b.
  const steps = [
    [["2","x₁","x₂"], [4,8,15], [0,9], "Solve row 0. Divide 4 by 2 to get x₀ = 2."],
    [["2","x₁","x₂"], [4,6,11], [3,6,13,14], "Subtract 1 × 2 from 8 and 2 × 2 from 15. The two rows can change together."],
    [["2","3","x₂"], [4,6,11], [4,10], "Solve row 1. Divide 6 by 2 to get x₁ = 3."],
    [["2","3","x₂"], [4,6,8], [7,14], "Subtract 1 × 3 from 11. Only the last row changes."],
    [["2","3","4"], [4,6,8], [8,11], "Solve row 2. Divide 8 by 2 to get x₂ = 4."]
  ];
  let step = 0;
  function showStep(i) {
    step = i;
    const [x, b, changed, note] = steps[i];
    const a = [2,0,0, i < 1 ? 1 : 0,2,0, i < 1 ? 2 : 0,i < 3 ? 1 : 0,2];
    const values = [...a, ...x, ...b];
    cells.forEach((cell, k) => {
      cell.textContent = values[k];
      cell.className = changed.includes(k) ? (i % 2 ? "update" : "pivot") : "";
    });
    matrix.setAttribute("aria-label", "A in row order " + a.join(", ") +
      ". Unknowns " + x.join(", ") + ". Right-hand side " + b.join(", "));
    prev.disabled = i === 0;
    next.textContent = i === steps.length - 1 ? "Restart" : "Next →";
    solve.querySelector(".trsm-actions span").textContent = (i + 1) + " / " + steps.length;
    solve.querySelector(".trsm-result").textContent = note;
  }
  prev.addEventListener("click", () => showStep(step - 1));
  next.addEventListener("click", () => showStep((step + 1) % steps.length));
  showStep(0);
  solve.querySelector(".trsm-actions").hidden = false;

  const strides = banks.querySelectorAll("button");
  const column = banks.querySelector("input");
  let pitch = 32;
  function showBanks() {
    const i = Number(column.value);
    banks.querySelector("output").value = i;
    const dots = [];
    for (let lane = 0; lane < 32; ++lane) {
      const bank = (lane * pitch + i) % 32;
      dots.push("M" + (bank * 10 + 5) + " " + (lane * 10 + 5) + "h0.1");
    }
    banks.querySelector("#bank-reads").setAttribute("d", dots.join(" "));
    const summary = pitch === 32
      ? "32 different words in bank " + i + ". The other 31 banks have no requests."
      : "One word per bank. Lane 0 reads bank " + i + " and lane 31 reads bank " + ((i + 31) % 32) + ".";
    banks.querySelector(".trsm-result").textContent = summary;
    banks.querySelector("svg").setAttribute("aria-label", summary);
    strides.forEach((button, k) => button.setAttribute("aria-pressed", pitch === 32 + k));
  }
  strides.forEach((button, k) => button.addEventListener("click", () => {
    pitch = 32 + k;
    showBanks();
  }));
  column.addEventListener("input", showBanks);
  showBanks();
  banks.querySelector(".trsm-choice").hidden = false;
  banks.querySelector(".pivot-control").hidden = false;

  const buttons = race.querySelectorAll("button");
  function showOrder(ordered) {
    buttons.forEach((button, i) => button.setAttribute("aria-pressed", i === Number(ordered)));
    race.querySelector("#trsm-edge").setAttribute("visibility", ordered ? "visible" : "hidden");
    race.querySelector("svg").setAttribute("aria-label", ordered
      ? "Update 21 waits for both solve 1 and update 20. Both updates finish before solve 2."
      : "Updates 20 and 21 both precede solve 2 but can run concurrently.");
    const trace = ordered
      ? [["Read 15","—",15], ["Write 11","—",11], ["—","Read 11",11], ["—","Write 8",8]]
      : [["Read 15","—",15], ["—","Read 15",15], ["Write 11","—",11], ["—","Write 12",12]];
    race.querySelectorAll("tbody tr").forEach((row, i) => {
      trace[i].forEach((v, j) => row.cells[j + 1].textContent = v);
    });
    race.querySelector(".trsm-result").textContent = ordered
      ? "x₂ = 8 / 2 = 4. The second update reads 11 and keeps both subtractions."
      : "x₂ = 12 / 2 = 6. The subtraction of 4 is lost.";
  }
  buttons.forEach((button, i) => button.addEventListener("click", () => showOrder(i === 1)));
  race.querySelector(".trsm-choice").hidden = false;
})();
