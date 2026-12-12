import { loadMarkdown } from "https://cdn.jsdelivr.net/npm/@hacknock/lobster@0.6/dist/lobster.js";
import highlighter from "https://cdn.jsdelivr.net/npm/@highlightjs/cdn-assets@11.12.0/es/highlight.min.js";

const content = document.getElementById("content");
const contents = document.getElementById("contents");
const navigation = contents.querySelector("nav");
const wideLayout = window.matchMedia("(min-width: 64rem)");

const buildNavigation = () => {
  const links = new Map();
  for (const heading of content.querySelectorAll("h2[id], h3[id]")) {
    const link = document.createElement("a");
    link.href = `#${heading.id}`;
    link.textContent = heading.textContent;
    link.className = heading.localName === "h2" ? "section" : "subsection";
    navigation.append(link);
    links.set(heading, link);
  }
  return links;
};

const highlightCurrentSection = (links) => {
  const headings = [...links.keys()];
  let currentLink;
  const update = () => {
    const heading = headings.findLast((heading) => heading.getBoundingClientRect().top < 120);
    const link = links.get(heading);
    if (link === currentLink) return;
    currentLink?.removeAttribute("aria-current");
    link?.setAttribute("aria-current", "true");
    currentLink = link;
    if (!link || !wideLayout.matches) return;
    const overflowTop = link.offsetTop - contents.scrollTop;
    if (overflowTop < 48 || overflowTop > contents.clientHeight - 64) {
      contents.scrollTop = link.offsetTop - contents.clientHeight / 2;
    }
  };
  addEventListener("scroll", update, { passive: true });
  update();
};

const scrollToHash = () => {
  if (location.hash) document.getElementById(decodeURIComponent(location.hash.slice(1)))?.scrollIntoView();
};

const syncContentsVisibility = () => {
  contents.open = wideLayout.matches;
};

syncContentsVisibility();
wideLayout.addEventListener("change", syncContentsVisibility);
navigation.addEventListener("click", () => {
  if (!wideLayout.matches) contents.open = false;
});

await loadMarkdown("./content.md", content);
content.querySelectorAll("pre code[class^='language-']").forEach((code) => highlighter.highlightElement(code));
const navigationLinks = buildNavigation();
scrollToHash();
highlightCurrentSection(navigationLinks);
