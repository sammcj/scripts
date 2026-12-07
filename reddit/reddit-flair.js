// Reddit flair template editor - paste into the console on any www.reddit.com page.
// Works around the broken /mod/<sub>/postflair and /userflair pages.
//
//   await flair.init("LocalLLaMA")            // resolve subreddit id + csrf token
//   await flair.list("post")                  // "post" (link flair) or "user"
//   await flair.set("post", "<id>", { bg: "#6B4423" })
//   await flair.set("post", "<id>", { bg: "#F4B8D0", fg: "DARK", text: "New Text" })
//   await flair.setMany("post", [{ id: "...", bg: "#..." }, { id: "...", bg: "#..." }])
//
// Caveats:
//  - The update mutation REPLACES the template. Fields you omit are pulled from the
//    current listing where possible, but cssClass is not exposed there. If a flair
//    uses a css class, pass it explicitly or it gets cleared.
//  - csrf_token lives in an HttpOnly cookie. If auto-detection fails, capture one by
//    saving any flair on a working subreddit with devtools open, then:
//      flair.csrf = "<token>";

const flair = {
  sub: null,
  subredditId: null,
  csrf: null,

  async init(sub) {
    this.sub = sub;
    const about = await (await fetch(`/r/${sub}/about.json`, { credentials: "include" })).json();
    this.subredditId = about?.data?.name ?? null;
    this.csrf = this.csrf ?? document.cookie.match(/csrf_token=([^;]+)/)?.[1] ?? null;
    if (!this.subredditId) throw new Error(`could not resolve subreddit id for ${sub}`);
    console.log(`sub: ${sub} (${this.subredditId})`, this.csrf ? "| csrf ok" : "| csrf MISSING - set flair.csrf manually");
    return this.subredditId;
  },

  // Fetches the server-rendered mod partial, which still works even when the
  // full mod page fails to hydrate.
  async list(kind = "post") {
    const path = kind === "user" ? "userflair" : "postflair";
    const res = await fetch(`/svc/shreddit/mod/${path}/${this.sub}`, {
      credentials: "include",
      headers: { Accept: "text/vnd.reddit.partial+html, text/html;q=0.9" },
    });
    if (!res.ok) throw new Error(`${path} partial returned ${res.status}`);

    const uuid = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i;
    const doc = new DOMParser().parseFromString(await res.text(), "text/html");

    const rows = [...doc.querySelectorAll("tr")]
      .filter((row) => uuid.test(row.outerHTML))
      .map((row) => {
        const label = row.textContent.replace(/\s+/g, " ").trim();
        const bg = row.outerHTML.match(/background-color:\s*([^;"']+)/i)?.[1] ?? null;
        return {
          id: row.outerHTML.match(uuid)[0],
          text: label.replace(/\s*(Everyone|Mods only)\s*Copy ID.*$/i, "").trim(),
          bg: bg === "transparent" ? null : bg,
          modOnly: /Mods only/i.test(label),
        };
      });

    console.table(rows);
    return rows;
  },

  // WCAG relative luminance, used to pick LIGHT vs DARK text when fg is omitted.
  autoFg(hex) {
    const channel = (v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
    const [r, g, b] = [1, 3, 5].map((i) => channel(parseInt(hex.slice(i, i + 2), 16) / 255));
    const luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    return luminance > 0.45 ? "DARK" : "LIGHT";
  },

  async set(kind, id, patch = {}) {
    if (!this.subredditId) throw new Error("call flair.init(sub) first");
    if (!this.csrf) throw new Error("no csrf token - set flair.csrf manually");

    const current = (await this.list(kind)).find((row) => row.id === id);
    if (!current) throw new Error(`no ${kind} flair template with id ${id}`);

    const bg = patch.bg ?? current.bg;
    const input = {
      subredditId: this.subredditId,
      text: patch.text ?? current.text,
      isEditable: patch.isEditable ?? false,
      flairType: kind === "user" ? "USER" : "POST",
      textColor: patch.fg ?? (bg ? this.autoFg(bg) : "DARK"),
      backgroundColor: bg,
      isModOnly: patch.modOnly ?? current.modOnly,
      cssClass: patch.cssClass ?? "",
      maxEmojis: patch.maxEmojis ?? 10,
      allowableContent: patch.allowableContent ?? "TEXT",
      flairTemplateId: id,
    };

    const res = await fetch("/svc/shreddit/graphql", {
      method: "POST",
      credentials: "include",
      headers: { Accept: "application/json", "Content-Type": "application/json" },
      body: JSON.stringify({ operation: "UpdateSubredditFlair", variables: { input }, csrf_token: this.csrf }),
    });

    const body = await res.text();
    console.log(res.ok ? "ok" : "FAILED", input.text, res.status, body.slice(0, 200));
    if (!res.ok) throw new Error(`${input.text}: ${res.status}`);
    return input;
  },

  async setMany(kind, patches) {
    const results = [];
    for (const { id, ...patch } of patches) {
      results.push(await this.set(kind, id, patch));
      await new Promise((resolve) => setTimeout(resolve, 400));
    }
    return results;
  },
};

window.flair = flair;
console.log("ready - start with: await flair.init('LocalLLaMA')");
