// The picker on the runbook page: ranks the rooms by the ticked tags.
(() => {
  const finder = document.getElementById("finder");
  if (!finder) return;
  const rooms = JSON.parse(finder.querySelector("script").textContent);
  const boxes = [...finder.querySelectorAll("input")];
  const result = finder.querySelector("[aria-live]");
  const label = Object.fromEntries(boxes.map((b) => [b.value, b.parentElement.textContent.trim()]));
  // A tag that few rooms have says more than one that many have.
  const weight = Object.fromEntries(boxes.map((b) =>
    [b.value, 1 / Math.sqrt(rooms.filter(([, , signs]) => signs.includes(b.value)).length)]));
  const sum = (tags) => tags.reduce((total, tag) => total + weight[tag], 0);

  // "Slow" and "errors" fit many rooms: ask for what tells them apart.
  const followUps = [{ tag: "slow", ask: "Slow has many causes. Do you also see one of these?",
    answers: ["cpu_high", "cpu_low", "steps"] },
  { tag: "errors", ask: "What do the errors say, or when did they begin?",
    answers: ["tls", "denied", "names", "deploy"] }];

  function followUp(seen) {
    return followUps
      .filter(({ tag, answers }) => seen.includes(tag) && !answers.some((a) => seen.includes(a)))
      .map(({ ask, answers }) => {
        const question = document.createElement("p");
        question.className = "follow-up";
        question.append(`${ask} `);
        for (const answer of answers) {
          const button = document.createElement("button");
          button.type = "button";
          button.textContent = label[answer];
          button.addEventListener("click", () => {
            boxes.find((b) => b.value === answer).checked = true;
            rank();
          });
          question.append(button, " ");
        }
        return question;
      });
  }

  function rank() {
    const seen = boxes.filter((b) => b.checked).map((b) => b.value);
    const best = rooms
      .map(([id, title, signs, walkable]) => {
        const shared = signs.filter((tag) => seen.includes(tag));
        // 1 only when the ticked tags and the room's tags are the same.
        const score = sum(shared) / sum([...new Set([...seen, ...signs])]);
        return { id, title, walkable, score, shared, missing: signs.filter((tag) => !seen.includes(tag)) };
      })
      .filter((room) => room.score > 0)
      .sort((a, b) => b.score - a.score);

    // A root cause has nowhere to walk back to, so it must not crowd out the
    // rooms that do: the two are listed apart.
    const parts = [];
    const group = (heading, found) => {
      if (!found.length) return;
      const title = document.createElement("p");
      title.textContent = heading;
      parts.push(title, listOf(found));
    };
    group("Start here and walk back:", best.filter((room) => room.walkable).slice(0, 5));
    group("Or it may already be this cause:", best.filter((room) => !room.walkable).slice(0, 5));
    result.replaceChildren(...(seen.length ? [...followUp(seen), ...parts] : ["Tick at least one."]));
  }

  // Labels as they read inside a sentence; "CPU" keeps its capitals.
  const names = (tags) => tags.map((t) => label[t].replace(/^[A-Z](?=[a-z ])/, (c) => c.toLowerCase())).join("; ");

  function listOf(rooms) {
    const list = document.createElement("ol");
    for (const room of rooms) {
      const item = document.createElement("li");
      const link = document.createElement("a");
      link.href = `#${room.id}`;
      link.textContent = room.title;
      item.append(link);
      item.append(` (matched: ${names(room.shared)})`);
      if (room.missing.length) item.append(` (do you also see: ${names(room.missing)}?)`);
      list.append(item);
    }
    return list;
  }

  finder.addEventListener("change", rank);
  finder.querySelector(":scope > button").addEventListener("click", () => {
    for (const box of boxes) box.checked = false;
    rank();
  });
  // Otherwise the arrow keys turn the book's pages.
  finder.addEventListener("keydown", (e) => e.stopPropagation());
  rank();
})();
