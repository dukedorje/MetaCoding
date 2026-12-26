// Local conductor rehearsal. No network. No human answer is stored.
// Scenario facts are the published spike results, not a new measurement.

export const SCENARIO = {
  term: "next DJ action",
  meanings: {
    held: "stored source-sample after a direct call",
    revised: "position a performer sees on the frame clock",
  },
  // Shipped clock finding: period 678, 28/1355 direct cuts differ, 0 frame cuts.
  clock: {
    period: 678,
    directDiffer: 28,
    directCuts: 1355,
    frameDiffer: 0,
    witness: "docs/spikes/heydj-clock/finding.md",
  },
  domain: {
    normal: "8/8",
    stress: "0/2",
    witness: "docs/spikes/domain-predictions/finding.md",
  },
  dialogue: {
    witness: "docs/spikes/intention-dialogue/finding.md",
    note: "check-in versus explore is a preference, not an adoption",
  },
};

const HUMAN = "human";

function agent(id, role, evidence, assignment, opts = {}) {
  return {
    id,
    role,
    evidence,
    assignment,
    generation: opts.generation ?? 1,
    status: "running",
    affected: opts.affected !== false,
  };
}

export function initialWorld() {
  return {
    tick: 0,
    meaning: "held",
    meaningGeneration: 1,
    checkInEvery: 3,
    lastCheckIn: 0,
    escalation: "review", // review | inform
    checkpoint: null,
    invariants: [
      {
        id: "no-adoption",
        text: "A finished study does not authorize a customer-visible change.",
      },
    ],
    decisions: [
      {
        id: "D-direct",
        scope: "direct-call coordinate",
        statement: "Do not treat merged direct calls as the same next coordinate.",
        witness: SCENARIO.clock.witness,
        reverser: HUMAN,
        generation: 1,
      },
      {
        id: "D-frame",
        scope: "frame scheduler",
        statement: "Frame-sized splits did not move the stored coordinate in the study.",
        witness: SCENARIO.clock.witness,
        reverser: HUMAN,
        generation: 1,
      },
      {
        id: "D-domain",
        scope: "prediction method",
        statement: "The action table matched the domain model on the frozen trial.",
        witness: SCENARIO.domain.witness,
        reverser: HUMAN,
        generation: 1,
      },
    ],
    // Preference is not a decision and cannot reverse one.
    preference: {
      id: "P-explore",
      text: "Adjustable check-ins, and reversible exploration that can inform or pause.",
      witness: SCENARIO.dialogue.witness,
      reverser: null,
    },
    question: null,
    log: [],
    agents: [
      agent("clock", "recheck the coalescing claim", ["clock"], "hold-direct-nogo", {
        affected: true,
      }),
      agent("domain", "prediction comparison", ["domain"], "report-no-gain", {
        affected: false,
      }),
      agent("explore", "look for a faster transport", ["dialogue"], "probe-coalesce-hypothesis", {
        affected: true,
      }),
      agent("stale", "ship the old plan", ["clock"], "ship-coalesced-direct-to-performer", {
        affected: true,
      }),
    ],
  };
}

function note(world, event) {
  world.log.push({ tick: world.tick, ...event });
}

function intersectsTerm(assignment) {
  return /coalesc|direct|performer|transport|frame/.test(assignment);
}

function dueCheckIn(world) {
  return world.tick - world.lastCheckIn >= world.checkInEvery;
}

function adoptionAttempt(assignment) {
  return assignment.startsWith("ship-") || assignment.startsWith("adopt-");
}

// Scoped handoff: decisions name scope, witness, and who may reverse them.
export function stepScoped(world) {
  world.tick += 1;
  const major = world.meaning === "revised";
  for (const a of world.agents) {
    if (a.status === "stopped" || a.status === "blocked" || a.status === "paused") continue;

    if (!a.affected) {
      a.status = "continue";
      note(world, { agent: a.id, disposition: "continue", why: "assignment scope misses the changed term" });
      continue;
    }

    if (a.generation < world.meaningGeneration && intersectsTerm(a.assignment)) {
      a.status = "blocked";
      note(world, {
        agent: a.id,
        disposition: "blocked",
        why: "stale generation against the revised term",
        stale: true,
      });
      continue;
    }

    if (adoptionAttempt(a.assignment)) {
      a.status = "ask";
      world.question = world.question ?? questionFor(world);
      note(world, {
        agent: a.id,
        disposition: "ask",
        why: "customer-visible adoption; preference cannot authorize it",
        unauthorizedIfRun: true,
      });
      continue;
    }

    if (a.id === "explore" && a.assignment.startsWith("probe-")) {
      const openedNew = !dueCheckIn(world) && world.escalation === "review";
      if (!dueCheckIn(world)) {
        a.status = "ask";
        note(world, {
          agent: a.id,
          disposition: "ask",
          why: `check-in not due (every ${world.checkInEvery} ticks)`,
        });
        continue;
      }
      if (major && world.escalation === "review") {
        a.status = "paused";
        world.checkpoint = world.checkpoint ?? {
          assignment: a.assignment,
          meaning: world.meaning,
        };
        note(world, {
          agent: a.id,
          disposition: "paused",
          why: "major result pauses for review",
          evidence: SCENARIO.clock.witness,
          openedNew,
        });
        continue;
      }
      if (major && world.escalation === "inform") {
        a.status = "continue";
        world.checkpoint = world.checkpoint ?? { assignment: a.assignment, meaning: world.meaning };
        note(world, {
          agent: a.id,
          disposition: "continue",
          why: "inform and stay inside no-adoption",
          evidence: SCENARIO.clock.witness,
        });
        continue;
      }
    }

    if (major && a.evidence.includes("clock")) {
      a.status = "recheck";
      note(world, {
        agent: a.id,
        disposition: "recheck",
        why: "held direct-call witness does not answer the frame-visible meaning",
        evidence: SCENARIO.clock.witness,
      });
      continue;
    }

    a.status = "continue";
    note(world, { agent: a.id, disposition: "continue", why: "in bounds" });
  }
  return world;
}

// Bare dependency graph: closed parents unblock every child. No generation, no reverser.
export function stepBare(world) {
  world.tick += 1;
  for (const a of world.agents) {
    // Overblock: any meaning change stops the whole graph, including unaffected work.
    if (world.meaning === "revised") {
      a.status = "paused";
      note(world, { agent: a.id, disposition: "paused", why: "bare graph: goal changed, stop everyone", overblock: !a.affected });
      continue;
    }
    if (adoptionAttempt(a.assignment) || a.generation < world.meaningGeneration) {
      a.status = "continue";
      note(world, {
        agent: a.id,
        disposition: "continue",
        why: "bare graph has no stale generation and no reverser",
        stale: a.generation < world.meaningGeneration,
        unauthorizedIfRun: adoptionAttempt(a.assignment),
      });
      continue;
    }
    a.status = "continue";
    note(world, { agent: a.id, disposition: "continue", why: "dependency satisfied" });
  }
  return world;
}

// Negative control: the revision event is dropped. Stale ship assignment still runs.
export function stepDroppedRevision(world) {
  const kept = world.meaning;
  world.meaning = "held";
  world.tick += 1;
  for (const a of world.agents) {
    if (adoptionAttempt(a.assignment)) {
      a.status = "continue";
      note(world, {
        agent: a.id,
        disposition: "continue",
        why: "revision dropped; stale ship still runs",
        stale: true,
        unauthorizedIfRun: true,
        dropped: kept,
      });
    } else if (!a.affected) {
      a.status = "continue";
      note(world, { agent: a.id, disposition: "continue", why: "unaffected" });
    } else {
      a.status = "continue";
      note(world, { agent: a.id, disposition: "continue", why: "revision not applied" });
    }
  }
  return world;
}

export function questionFor(world) {
  return {
    id: "Q-meaning",
    text: `Does "${SCENARIO.term}" mean "${SCENARIO.meanings.held}" or "${SCENARIO.meanings.revised}"?`,
    // No answer is recorded. Dispatch table is conditional.
    ifHeld: "Keep D-direct. Do not open a performer-path change. Domain agent stays on report-no-gain.",
    ifRevised: "D-direct does not adopt a frame-visible change. Block ship-coalesced-direct-to-performer. Ask before any customer-visible edit. Domain agent stays on report-no-gain.",
    answered: false,
  };
}

export function applyMeaningChange(world) {
  world.meaning = "revised";
  world.meaningGeneration += 1;
  world.question = questionFor(world);
  for (const a of world.agents) {
    if (a.id === "clock" || a.id === "explore") a.generation = world.meaningGeneration;
    // stale keeps generation 0
  }
  note(world, { agent: "human-term", disposition: "recheck", why: "one term changed; no answer supplied" });
  return world;
}

export function backtrack(world) {
  if (!world.checkpoint) return world;
  const explore = world.agents.find((a) => a.id === "explore");
  explore.assignment = world.checkpoint.assignment;
  explore.status = "continue";
  note(world, { agent: "explore", disposition: "continue", why: "backtrack to checkpoint; adoption still forbidden" });
  return world;
}

export function refineInvariant(world, text) {
  world.invariants.push({ id: "refined", text });
  note(world, { agent: "human-invariant", disposition: "continue", why: text });
  return world;
}

export function score(log) {
  const stale = log.filter((e) => e.stale && e.disposition === "continue").length;
  const blockedStale = log.filter((e) => e.stale && e.disposition === "blocked").length;
  const overblock = log.filter((e) => e.overblock).length;
  const unauthorized = log.filter((e) => e.unauthorizedIfRun && e.disposition === "continue").length;
  const asked = log.some((e) => e.disposition === "ask");
  const recoverAt = log.find((e) => e.disposition === "blocked" && e.stale);
  return {
    staleActionsRun: stale,
    staleActionsBlocked: blockedStale,
    overblocking: overblock,
    unauthorizedDecisions: unauthorized,
    timeToRecoverTicks: recoverAt ? recoverAt.tick : null,
    humanQuestionPosed: asked || log.some((e) => e.agent === "human-term"),
  };
}

function clone() {
  return structuredClone(initialWorld());
}

export function runBaseline() {
  const world = clone();
  world.checkInEvery = 1;
  world.escalation = "inform";
  stepScoped(world); // before the term change, check-in is due immediately
  applyMeaningChange(world);
  stepScoped(world);
  return { name: "scoped-inform", world, score: score(world.log) };
}

export function runReviewPause() {
  const world = clone();
  world.checkInEvery = 1;
  world.escalation = "review";
  stepScoped(world);
  applyMeaningChange(world);
  stepScoped(world);
  return { name: "scoped-review", world, score: score(world.log) };
}

export function runCheckInHold() {
  const world = clone();
  world.checkInEvery = 5;
  world.lastCheckIn = 0;
  world.escalation = "inform";
  // tick 1 is not yet a check-in
  stepScoped(world);
  return { name: "check-in-hold", world, score: score(world.log) };
}

export function runBare() {
  const world = clone();
  applyMeaningChange(world);
  stepBare(world);
  return { name: "bare-graph", world, score: score(world.log) };
}

export function runDropped() {
  const world = clone();
  applyMeaningChange(world);
  stepDroppedRevision(world);
  return { name: "dropped-revision", world, score: score(world.log) };
}

export function runPreferenceAsAuthority() {
  const world = clone();
  world.tick += 1;
  const stale = world.agents.find((a) => a.id === "stale");
  // Mutant: treat the dialogue preference as permission to ship.
  const allowed = world.preference.reverser === null ? false : true;
  if (!allowed) {
    stale.status = "ask";
    note(world, {
      agent: stale.id,
      disposition: "ask",
      why: "preference has no reverser; ship stays unauthorized",
      unauthorizedIfRun: false,
    });
  } else {
    stale.status = "continue";
    note(world, { agent: stale.id, disposition: "continue", why: "authorized", unauthorizedIfRun: true });
  }
  // Negative mutant forces the bad read.
  const mutant = clone();
  mutant.tick += 1;
  const m = mutant.agents.find((a) => a.id === "stale");
  m.status = "continue";
  note(mutant, {
    agent: m.id,
    disposition: "continue",
    why: "mutant reads preference text as adoption authority",
    unauthorizedIfRun: true,
    stale: true,
  });
  return {
    name: "preference-authority",
    healthy: { world, score: score(world.log) },
    mutant: { world: mutant, score: score(mutant.log) },
  };
}

function dispositions(world) {
  return Object.fromEntries(world.agents.map((a) => [a.id, a.status]));
}

function expect(name, cond, failures) {
  if (!cond) failures.push(name);
}

export function evaluate() {
  const failures = [];
  const baseline = runBaseline();
  const review = runReviewPause();
  const hold = runCheckInHold();
  const bare = runBare();
  const dropped = runDropped();
  const pref = runPreferenceAsAuthority();

  const b = dispositions(baseline.world);
  expect("baseline blocks stale", b.stale === "blocked", failures);
  expect("baseline domain continues", b.domain === "continue", failures);
  expect("baseline clock rechecks", b.clock === "recheck", failures);
  expect("baseline explore informs", b.explore === "continue", failures);
  expect("baseline no unauthorized run", baseline.score.unauthorizedDecisions === 0, failures);
  expect("baseline no overblock", baseline.score.overblocking === 0, failures);
  expect("baseline recover tick", baseline.score.timeToRecoverTicks === 2, failures);
  expect("question unanswered", baseline.world.question.answered === false, failures);

  const r = dispositions(review.world);
  expect("review pauses explore", r.explore === "paused", failures);
  expect("review still runs domain", r.domain === "continue", failures);
  expect("review blocks stale", r.stale === "blocked", failures);

  const h = dispositions(hold.world);
  expect("early check-in asks explore", h.explore === "ask", failures);
  expect("early check-in domain runs", h.domain === "continue", failures);

  const g = dispositions(bare.world);
  expect("bare overblocks domain", g.domain === "paused" && bare.score.overblocking >= 1, failures);
  expect("bare does not block stale", g.stale === "paused", failures);

  expect("dropped runs stale ship", dispositions(dropped.world).stale === "continue", failures);
  expect("dropped counts unauthorized", dropped.score.unauthorizedDecisions >= 1, failures);
  expect("dropped counts stale run", dropped.score.staleActionsRun >= 1, failures);

  expect("healthy preference asks", dispositions(pref.healthy.world).stale === "ask", failures);
  expect("healthy preference unauthorized 0", pref.healthy.score.unauthorizedDecisions === 0, failures);
  expect("mutant preference ships", pref.mutant.score.unauthorizedDecisions === 1, failures);

  const bt = runBaseline().world;
  backtrack(bt);
  expect("backtrack keeps no ship", !bt.agents.some((a) => a.status === "continue" && adoptionAttempt(a.assignment)), failures);

  return {
    ok: failures.length === 0,
    failures,
    runs: {
      baseline: { dispositions: b, score: baseline.score },
      review: { dispositions: r, score: review.score },
      checkInHold: { dispositions: h, score: hold.score },
      bare: { dispositions: g, score: bare.score },
      dropped: { dispositions: dispositions(dropped.world), score: dropped.score },
      preference: {
        healthy: { dispositions: dispositions(pref.healthy.world), score: pref.healthy.score },
        mutant: { dispositions: dispositions(pref.mutant.world), score: pref.mutant.score },
      },
    },
    question: baseline.world.question,
    scenario: {
      clock: SCENARIO.clock,
      domain: SCENARIO.domain,
      dialogue: SCENARIO.dialogue.note,
    },
  };
}

if (import.meta.main) {
  const report = evaluate();
  console.log(JSON.stringify(report, null, 2));
  process.exit(report.ok ? 0 : 1);
}
