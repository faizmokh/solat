// Enable each option independently once its public release is available.
const release = {
  downloadURL: "https://github.com/faizmokh/solat/releases/download/v0.1.0/Solat-0.1.0.zip",
  caskPublished: true,
};

const downloadButton = document.querySelector(".download");
if (release.downloadURL) {
  const link = document.createElement("a");
  link.className = downloadButton.className;
  link.href = release.downloadURL;
  link.download = "";
  link.append(...downloadButton.childNodes);
  downloadButton.replaceWith(link);
}

const availability = document.querySelector("#availability");
if (release.caskPublished) {
  availability.textContent = release.downloadURL
    ? "Prayer times for Mac"
    : "Mac download coming soon";
} else if (release.downloadURL) {
  availability.textContent = "Homebrew coming soon";
}

const copy = document.querySelector("#copy");
const code = document.querySelector(".command code");
const feedback = document.querySelector(".command [role=status]");
let clearFeedback;
copy.addEventListener("click", async () => {
  clearTimeout(clearFeedback);
  try {
    await navigator.clipboard.writeText(code.textContent);
    copy.classList.add("copied");
    feedback.textContent = release.caskPublished
      ? "Copied"
      : "Copied · Cask not published yet";
  } catch {
    const selection = window.getSelection();
    selection.selectAllChildren(code);
    feedback.textContent = navigator.maxTouchPoints
      ? "Use Copy on the selected command"
      : "Press ⌘C to copy";
  }
  clearFeedback = setTimeout(() => {
    copy.classList.remove("copied");
    feedback.textContent = "";
  }, 2600);
});
const panel = document.querySelector("#download-panel");
function positionPanel() {
  if (!panel.matches(":popover-open")) return;
  const bounds = downloadButton.getBoundingClientRect();
  panel.style.top = bounds.bottom + 8 + "px";
  panel.style.left = Math.max(8, bounds.right - panel.offsetWidth) + "px";
}
panel.addEventListener("toggle", positionPanel);
window.addEventListener("resize", positionPanel);
window.addEventListener("scroll", () => panel.hidePopover());
