const { day, match, selected, validURL, taskKey } = require("./core.cjs");
const { collect, request, sources } = require("./sources.cjs");
const { json, cli } = require("./agents.cjs");
const { setTimeout: wait } = require("node:timers/promises");
const short = (r) => ({
  company: r.company,
  title: r.title,
  url: r.url,
  location: r.location,
});
const norm = (s) => s.toLowerCase().replace(/[^a-z0-9]/g, "");
const key = (r) => norm(r.company) + "|" + norm(r.title);
function session(update = () => {}) {
  const ctl = new AbortController(),
    review = new AbortController();
  const state = {
    running: true,
    total: 0,
    done: 0,
    found: 0,
    matches: 0,
    percent: 0,
    recent: [],
    message: "Preparing your search",
    log: [],
  };
  function emit(message, fields = {}) {
    Object.assign(state, fields);
    if (message) {
      state.message = message;
      state.log = [
        ...state.log.slice(-199),
        new Date().toLocaleTimeString() + "   " + message,
      ];
    }
    update({ ...state });
  }
  function control(action) {
    if (action === "stop") {
      state.stopped = true;
      ctl.abort();
      review.abort();
      emit("Stopping and saving matches…");
    }
    if (action === "skip" && state.reviewing) {
      state.skipped = true;
      review.abort();
      emit("Saving without further review…");
    }
    if (action === "pause" || action === "resume")
      emit(action === "pause" ? "Paused" : "Continuing your search", {
        paused: action === "pause",
      });
  }
  async function pause() {
    while (state.paused && !ctl.signal.aborted) await wait(150);
    ctl.signal.throwIfAborted();
  }
  return {
    state,
    emit,
    control,
    pause,
    signal: ctl.signal,
    review: review.signal,
  };
}
async function scan({
  c,
  packs,
  previous,
  seen = [],
  s = session(),
  fetcher = request,
  ask,
  retry = false,
  today = day(),
}) {
  const linked = [],
    interest = require("./interest.cjs");
  const list = sources(c, packs),
    agent = selected(c, today),
    ai = agent !== "none",
    same = previous?.date === today;
  const old = new Set(seen),
    roles = new Map(),
    urls = new Set(),
    excluded = [],
    errors = [],
    other = new Set();
  const add = (r) => {
    if (urls.has(r.url)) return;
    urls.add(r.url);
    const id = key(r),
      prior = roles.get(id);
    if (!prior) roles.set(id, r);
    else {
      const [best, alt] =
        r.source === "direct" && prior.source !== "direct"
          ? [r, prior]
          : [prior, r];
      roles.set(id, {
        ...best,
        also: [...(best.also || []), short(alt), ...(alt.also || [])],
      });
    }
  };
  // Settings may have changed since the earlier scan, so its roles have to match them as well.
  const dropped = new Set();
  if (same || retry)
    for (const r of previous.roles) {
      const info = retry || match(r, c, today);
      if (info && typeof info !== "string") add({ ...r });
      else {
        dropped.add(r.url);
        if (info) excluded.push({ ...short(r), reason: info });
      }
    }
  if (retry) {
    errors.push(...previous.errors);
    excluded.push(...previous.excluded);
  }
  const { state, emit, pause, signal } = s;
  emit(retry ? "Retrying review" : "Checking job boards", {
    total: retry ? 0 : list.length,
    matches: roles.size,
  });
  let cursor = 0;
  async function worker() {
    while (!signal.aborted && cursor < list.length) {
      const board = list[cursor++];
      try {
        await pause();
        emit("Checking " + board.name);
        const posts = await collect(
          board,
          c,
          async (u, b, raw) => {
            await pause();
            return fetcher(u, signal, b, raw);
          },
          pause,
          (ms) => wait(ms, null, { signal }),
        );
        await pause();
        state.found += posts.length;
        for (const p of posts) {
          const info = match(p, c, today);
          if (!info) continue;
          if (typeof info === "string") {
            if (excluded.length < 2500 && !dropped.has(p.url))
              excluded.push({ ...short(p), reason: info });
            continue;
          }
          if (
            board.ats === "linkedin" &&
            interest.enabled(c.sources) &&
            interest.source(p.url)
          )
            linked.push(p);
          if (!old.has(p.url) && !urls.has(p.url)) {
            add({ ...p, ...info, description: p.description.slice(0, 6000) });
            state.recent = [short(p), ...state.recent.slice(0, 4)];
          }
          other.add(p.url);
        }
      } catch (e) {
        if (signal.aborted) return;
        errors.push(
          board.name +
            " · " +
            (board.ats === "linkedin" && /HTTP (403|429|999)/.test(e.message)
              ? "LinkedIn blocked the scan for now. Try again later."
              : e.message.startsWith("HTTP")
                ? e.message
                : "Could not read this source. Try again later."),
        );
      }
      state.done++;
      emit(board.name + " checked · " + roles.size + " matches", {
        matches: roles.size,
        percent: Math.round(((ai ? 75 : 98) * state.done) / list.length),
      });
    }
  }
  if (!retry) await Promise.all(Array.from({ length: 5 }, worker));
  const brief = {
    profile: c.profile,
    locations: c.locations,
    exclude_locations: c.exclude_locations,
    role: c.field_keywords,
    levels: c.title_include,
    exclude: c.exclude_rules,
    instructions: c.extra_instructions,
    years: c.max_years_experience,
    remote: c.remote_ok,
  };
  let problem = "",
    failedAgent = "",
    reviewer = "";
  if (ai && !signal.aborted) {
    const lead = retry && previous.failedAgent ? previous.failedAgent : agent;
    const passes = [
      lead,
      ...(!retry && cli(agent) && c.ai.second_check
        ? [agent === "codex" ? "claude" : "codex"]
        : []),
    ];
    for (const k of passes) {
      if (s.review.aborted) break;
      try {
        emit("Preparing " + k + " review", { reviewing: true });
        const sites = [
          ...(c.sources.agent_sites || []),
          ...(errors.some((e) => e.startsWith("LinkedIn ·"))
            ? ["linkedin.com/jobs"]
            : []),
        ];
        if (cli(k) && sites.length && !retry && k === lead) {
          emit("Looking for openings on your extra sites");
          const links = json(
            await ask(
              k,
              "Find current openings on these public sites " +
                JSON.stringify(sites) +
                " matching " +
                JSON.stringify(brief) +
                '. Return only JSON {"jobs":[{"company":"","title":"","url":"","location":"","description":""}]} with verified links.',
              s.review,
              true,
            ),
          ).jobs;
          for (const j of links.slice(0, 30))
            if (
              validURL(j.url) &&
              !old.has(j.url) &&
              ["company", "title", "location", "description"].every(
                (f) => typeof j[f] === "string",
              )
            ) {
              const info = match(j, c, today);
              if (info && typeof info === "object")
                add({
                  ...short(j),
                  description: j.description.slice(0, 5000),
                  provider: k,
                  source: "agent",
                  ...info,
                });
            }
        }
        const batch = [...roles.values()]
          .filter((r) => r.reviewed !== k)
          .slice(0, 100);
        for (let i = 0; i < batch.length && !s.review.aborted; i += 8) {
          await pause();
          const chunk = batch.slice(i, i + 8);
          emit(
            "Reviewing " +
              (i + 1) +
              "–" +
              (i + chunk.length) +
              " of " +
              batch.length +
              " with " +
              k,
            {
              percent:
                75 +
                Math.floor(
                  (24 * (passes.indexOf(k) + i / batch.length)) / passes.length,
                ),
            },
          );
          const posts = chunk.map((r, id) => ({
            ...short(r),
            id,
            text: r.description?.slice(0, c.ai.quick_review ? 1200 : 5000),
          }));
          const answer = json(
            await ask(
              k,
              "Review against " +
                JSON.stringify(brief) +
                '. Keep uncertain matches, reject only clear conflicts. Return only JSON {"reviews":[{"id":0,"keep":true,"reason":"short evidence"}]} for every ID. Jobs ' +
                JSON.stringify(posts),
              s.review,
            ),
          );
          if (s.review.aborted) break;
          const checks = chunk.map((_, id) =>
            answer.reviews?.find((x) => x.id === id),
          );
          if (
            checks.some(
              (x) =>
                typeof x?.keep !== "boolean" || typeof x.reason !== "string",
            )
          )
            throw Error("Incomplete review. Retry with this agent.");
          chunk.forEach((r, id) => {
            const a = checks[id];
            r.reviewed = k;
            r.unchecked = false;
            if (a.keep) r.why = [a.reason, ...r.why].slice(0, 3);
            else {
              roles.delete(key(r));
              excluded.push({ ...short(r), reason: k + " · " + a.reason });
            }
          });
        }
        if (!s.review.aborted) reviewer = k;
      } catch (e) {
        if (!s.review.aborted) {
          problem = e.message;
          failedAgent = k;
        }
        break;
      }
    }
    for (const r of roles.values()) if (!r.reviewed) r.unchecked = true;
  }
  const result = [...roles.values()];
  interest.attach(result, linked);
  const tasks = new Map();
  for (const t of [
    ...(previous?.deadlines || []).filter((t) => !t.manual),
    ...result
      .filter((r) => r.closes)
      .map((r) => ({
        company: r.company,
        what: r.title,
        due: r.closes,
        url: r.url,
        kind: "closing",
      })),
    ...c.deadlines.map((t) => ({ ...t, manual: true })),
  ])
    if (t.due >= today) tasks.set(taskKey(t), t);
  const status = signal.aborted
    ? "Stopped"
    : problem
      ? "Review incomplete"
      : errors.length
        ? "Some sources unavailable"
        : state.skipped
          ? "Review skipped"
          : "Scan complete";
  const summary = {
    date: today,
    time: new Date().toISOString(),
    state: status,
    lead: "Scout",
    reviewer,
    agentProblem: problem,
    failedAgent,
    roles: result,
    excluded,
    errors,
    deadlines: [...tasks.values()].sort((a, b) => a.due.localeCompare(b.due)),
    found: retry ? previous.found : state.found,
    headline:
      result.length +
      " matching " +
      (result.length === 1 ? "role" : "roles") +
      " · " +
      tasks.size +
      " upcoming deadlines",
  };
  emit(status, {
    percent: signal.aborted ? state.percent : 100,
    matches: result.length,
    reviewing: false,
  });
  // A role ruled out by the settings can come back if they change again.
  const known = new Set([...seen, ...other, ...urls]);
  for (const u of dropped) if (!urls.has(u)) known.delete(u);
  return { summary, seen: [...known] };
}
module.exports = { session, scan, short };
