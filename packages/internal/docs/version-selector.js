// Adds a version selector to the menu bar. The site has each release's book
// under /YY.MM/, the newest one also at the root, and the list of versions
// (newest first) in /versions.json, all put together by
// .github/workflows/docs.yml. A local build has no list, so no selector.
(async () => {
  const book = new URL(path_to_root || ".", document.baseURI);
  const [, site, version] = book.pathname.match(/^(.*?\/)(?:(\d\d\.\d\d)\/)?$/);

  const response = await fetch(`${site}versions.json`).catch(() => null);
  if (!response?.ok) return;
  const versions = await response.json();
  const current = version ?? versions[0];

  const select = document.createElement("select");
  select.className = "version-selector";
  select.title = "Version";
  select.setAttribute("aria-label", "Documentation version");
  for (const v of versions) select.add(new Option(v, v, v === current, v === current));

  // mdBook's shortcuts (arrows change chapter, s searches) listen on document
  select.addEventListener("keydown", (event) => event.stopPropagation());

  select.addEventListener("change", async () => {
    const home = `${site}${select.value}/`;
    const page = home + location.pathname.slice(book.pathname.length);
    select.value = current; // what the back button should show
    const exists = await fetch(page, { method: "HEAD" }).catch(() => null);
    location.href = exists?.ok ? page + location.hash : home;
  });

  document.querySelector(".right-buttons").prepend(select);
})();
