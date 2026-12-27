const dialog = document.querySelector("dialog");
const viewport = dialog.querySelector(".enlarged");
for (const trigger of document.querySelectorAll(".shot button")) {
  trigger.onclick = () => {
    const img = trigger.querySelector("img");
    const isWeek = trigger.closest(".timetable");
    const title = isWeek ? "21–27 Dec 2026" : "Kuala Lumpur · 23 Dec 2026";
    dialog.querySelector("span").textContent = title;
    dialog.setAttribute("aria-label", img.alt);
    viewport.replaceChildren(img.cloneNode());
    dialog.showModal();
    viewport.scrollTo(0, 0);
  };
}
dialog.querySelector("button").onclick = () => dialog.close();
dialog.onclick = (event) => {
  if (event.target !== dialog) return;
  const box = dialog.getBoundingClientRect();
  if (
    event.clientX < box.left ||
    event.clientX > box.right ||
    event.clientY < box.top ||
    event.clientY > box.bottom
  )
    dialog.close();
};
