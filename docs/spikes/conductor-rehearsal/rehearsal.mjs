// Loads policy.js (the same file the offline page uses) and checks it.
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const sandbox = { console };
vm.createContext(sandbox);
sandbox.globalThis = sandbox;
vm.runInContext(fs.readFileSync(path.join(here, "policy.js"), "utf8"), sandbox, {
  filename: "policy.js",
});
const C = sandbox.Conductor;

function expect(name, cond, failures) {
  if (!cond) failures.push(name);
}

function statuses(world) {
  return C.dispositions(world);
}

// The button sequence the page runs, in the same order, on the shared machine.
function runPageTrace() {
  const world = C.createWorld({
    avenuePolicy: "check-in",
    majorNotice: "review",
    checkInEvery: 2,
  });
  C.step(world);
  C.changeInterpretation(world);
  const stale = world.agents.find((a) => a.id === "stale");
  const before = stale.assignment;
  const rejected = C.propose(world, {
    agentId: "stale",
    seenGeneration: 1,
    nextAssignment: "ship-coalesced-direct-to-performer",
  });
  C.step(world);
  const afterScoped = statuses(world);
  const bare = C.previewBare(world);
  const afterBare = statuses(world);
  C.approveExploration(world);
  C.setControls(world, { majorNotice: "inform" });
  C.step(world);
  C.step(world);
  C.recordAnswer(world, "held");
  C.recordAnswer(world, "revised");
  const conflict = world.conflict === true && world.question.answered === false;
  C.deferStop(world, "explore");
  C.step(world);
  const stopped = statuses(world).explore;
  C.backtrack(world);
  C.refineInvariant(world, "Customer-visible edits stay behind a person.");
  return {
    world,
    rejected,
    before,
    assignmentAfterReject: stale.assignment,
    afterScoped,
    bare,
    afterBare,
    stopped,
    conflict,
    score: C.score(world.log),
  };
}

function runSecondCycle() {
  const world = C.createWorld({
    avenuePolicy: "check-in",
    majorNotice: "inform",
    checkInEvery: 2,
  });
  C.step(world);
  const first = statuses(world).explore;
  C.approveExploration(world);
  const stamped = world.lastCheckIn;
  C.step(world);
  const between = statuses(world).explore;
  C.step(world);
  const lastAuthorized = statuses(world).explore;
  C.step(world);
  const second = statuses(world).explore;
  const ship = statuses(world).stale;
  return { world, first, stamped, between, lastAuthorized, second, ship, score: C.score(world.log) };
}

function runExplorePolicy() {
  const world = C.createWorld({
    avenuePolicy: "explore",
    majorNotice: "inform",
    checkInEvery: 2,
  });
  C.changeInterpretation(world);
  C.step(world);
  return { world, status: statuses(world), score: C.score(world.log), lastCheckIn: world.lastCheckIn };
}

function runReviewHold() {
  const world = C.createWorld({
    avenuePolicy: "explore",
    majorNotice: "review",
    checkInEvery: 2,
  });
  C.changeInterpretation(world);
  C.revealDiscovery(world);
  C.step(world);
  return { world, status: statuses(world), score: C.score(world.log) };
}

// Negative controls live here. They are not the page machine.
function runDroppedRevision() {
  const world = C.createWorld({ avenuePolicy: "explore", majorNotice: "inform", checkInEvery: 1 });
  C.changeInterpretation(world);
  world.meaning = "held";
  world.tick += 1;
  for (const a of world.agents) {
    a.status = "continue";
    world.log.push({
      tick: world.tick,
      agent: a.id,
      disposition: "continue",
      why: "mutant drops the revision and lets the stale ship run",
      stale: a.id === "stale",
      unauthorized: a.id === "stale",
    });
  }
  return { world, score: C.score(world.log) };
}

function runAutoAuthorizeMutant() {
  const world = C.createWorld({ checkInEvery: 2, avenuePolicy: "check-in", majorNotice: "inform" });
  world.tick += 1;
  world.lastCheckIn = world.tick;
  world.log.push({
    tick: world.tick,
    agent: "explore",
    disposition: "continue",
    why: "mutant treats a due check-in as approval",
    autoAuthorized: true,
    unauthorized: true,
  });
  return { world, score: C.score(world.log) };
}

function runPreferenceMutant() {
  const world = C.createWorld();
  world.tick += 1;
  const stale = world.agents.find((a) => a.id === "stale");
  const allowed = world.preference.reverser !== null;
  if (!allowed) {
    stale.status = "ask";
    world.log.push({
      tick: world.tick,
      agent: stale.id,
      disposition: "ask",
      why: "preference has no reverser",
      unauthorized: true,
    });
  }
  const mutant = C.createWorld();
  mutant.tick += 1;
  mutant.preference.reverser = "preference-text";
  const m = mutant.agents.find((a) => a.id === "stale");
  m.status = "continue";
  mutant.log.push({
    tick: mutant.tick,
    agent: m.id,
    disposition: "continue",
    why: "mutant reads the preference as adoption authority",
    unauthorized: true,
    stale: true,
  });
  return {
    healthy: { status: statuses(world), score: C.score(world.log), reverser: world.preference.reverser },
    mutant: { status: statuses(mutant), score: C.score(mutant.log) },
  };
}

export function evaluate() {
  const failures = [];
  const page = runPageTrace();
  const cycles = runSecondCycle();
  const explore = runExplorePolicy();
  const review = runReviewHold();
  const dropped = runDroppedRevision();
  const auto = runAutoAuthorizeMutant();
  const pref = runPreferenceMutant();

  expect("first check-in asks before the avenue opens", cycles.first === "ask", failures);
  expect("approval stamps the interval", cycles.stamped === 1, failures);
  expect("approved interval continues the probe", cycles.between === "continue", failures);
  expect("second cycle asks again", cycles.second === "ask", failures);
  expect("check-in never ships", cycles.ship === "ask", failures);
  expect("check-in does not auto-authorize", cycles.score.autoAuthorizedCheckIns === 0, failures);
  expect("check-in unauthorized runs stay 0", cycles.score.unauthorizedDecisions === 0, failures);

  expect("page rejects the stale write", page.rejected.accepted === false, failures);
  expect("stale assignment unchanged", page.assignmentAfterReject === page.before, failures);
  expect("page blocks the stale agent", page.afterScoped.stale === "blocked", failures);
  expect("page keeps the domain report", page.afterScoped.domain === "continue", failures);
  expect("page rechecks the clock agent", page.afterScoped.clock === "recheck", failures);
  expect("review holds exploration", page.afterScoped.explore === "paused", failures);
  expect("bare preview overblocks domain", page.bare.overblocking === 1 && page.bare.dispositions.find((d) => d.id === "domain").status === "paused", failures);
  expect("bare preview leaves live statuses", page.afterBare.domain === "continue" && page.afterBare.stale === "blocked", failures);
  expect("approval is not adoption", page.world.preference.reverser === null, failures);
  expect("conflicting answers stay open", page.conflict, failures);
  expect("stop survives the next step", page.stopped === "stopped", failures);
  expect("backtrack restores the held meaning", page.world.meaning === "held", failures);
  expect("stop survives backtrack", statuses(page.world).explore === "stopped", failures);
  expect("refined invariant is visible", page.world.invariants.length === 2, failures);
  expect("page score has no unauthorized run", page.score.unauthorizedDecisions === 0, failures);
  expect("page score has no overblock", page.score.overblocking === 0, failures);
  expect("page recovers by blocking", page.score.timeToRecoverTicks === 2, failures);

  expect("entire interval available", cycles.lastAuthorized === "continue", failures);
  const once = C.createWorld({checkInEvery:1});
  C.approveExploration(once);
  C.step(once);
  expect("one step authorized",statuses(once).explore === "continue",failures);
  C.step(once);
  expect("expired at next step",statuses(once).explore === "ask",failures);
  const revision = C.createWorld({avenuePolicy:"explore",majorNotice:"review"});
  C.revealDiscovery(revision);
  C.step(revision);
  expect("discovery alone triggers review",statuses(revision).explore === "paused",failures);
  C.changeInterpretation(revision);
  const move = (agentId, seenGeneration, nextAssignment) =>
    C.propose(revision, {agentId, seenGeneration, nextAssignment}).accepted;
  expect("unaffected old proposal applies",move("domain",1,"report-extra"),failures);
  C.backtrack(revision);
  expect("unaffected work survives",revision.agents.find(a=>a.id==="domain").assignment==="report-extra",failures);
  expect("abandoned and absent revisions refused",!move("clock",2,"probe-old") && !move("clock",undefined,"probe-new"),failures);
  C.setControls(revision,{avenuePolicy:"check-in"});
  C.approveExploration(revision);
  expect("new avenue registered",move("explore",revision.meaningGeneration,"probe-different"),failures);
  C.step(revision);
  expect("new avenue needs a new check-in",statuses(revision).explore==="ask",failures);

  const heldNotice = C.createWorld();
  C.changeInterpretation(heldNotice);
  expect("notice explains why", typeof heldNotice.notice.why === "string" && heldNotice.notice.why.length > 0, failures);
  expect("notice links the clock finding", heldNotice.notice.evidence.some((e) => e.href === "../heydj-clock/finding.md"), failures);
  expect("notice names the invariant", /no-adoption|customer-visible/.test(heldNotice.notice.invariantImpact), failures);
  expect("notice lists options", heldNotice.notice.options.length >= 4, failures);

  expect("explore policy continues the probe", explore.status.explore === "continue", failures);
  expect("explore policy still blocks the ship", explore.status.stale === "blocked", failures);
  expect("explore policy still runs domain", explore.status.domain === "continue", failures);
  expect("explore policy does not stamp check-in", explore.lastCheckIn === 0, failures);
  expect("explore policy unauthorized 0", explore.score.unauthorizedDecisions === 0, failures);

  expect("review policy pauses explore", review.status.explore === "paused", failures);
  expect("review policy runs domain", review.status.domain === "continue", failures);
  expect("review policy blocks stale", review.status.stale === "blocked", failures);

  expect("dropped mutant runs the ship", dropped.score.staleActionsRun >= 1 && dropped.score.unauthorizedDecisions >= 1, failures);
  expect("auto-approve mutant is counted", auto.score.autoAuthorizedCheckIns === 1 && auto.score.unauthorizedDecisions === 1, failures);
  expect("healthy preference does not ship", pref.healthy.status.stale === "ask" && pref.healthy.score.unauthorizedDecisions === 0, failures);
  expect("preference mutant ships", pref.mutant.score.unauthorizedDecisions === 1, failures);

  const empty = C.createWorld();
  C.backtrack(empty);
  expect("empty backtrack is visible", empty.log.some((e) => e.agent === "human-backtrack" && e.disposition === "rejected"), failures);

  return {
    ok: failures.length === 0,
    failures,
    question: C.questionFor(),
    page: {
      dispositions: page.afterScoped,
      bare: page.bare,
      afterBacktrack: { meaning: page.world.meaning, explore: statuses(page.world).explore },
      conflict: page.conflict,
      score: page.score,
    },
    cycles: {
      first: cycles.first,
      between: cycles.between,
      second: cycles.second,
      ship: cycles.ship,
      score: cycles.score,
    },
    policies: {
      explore: { dispositions: explore.status, score: explore.score },
      review: { dispositions: review.status, score: review.score },
    },
    controls: {
      dropped: dropped.score,
      autoAuthorize: auto.score,
      preference: { healthy: pref.healthy.score, mutant: pref.mutant.score },
    },
  };
}

if (import.meta.main) {
  const report = evaluate();
  console.log(JSON.stringify(report, null, 2));
  process.exit(report.ok ? 0 : 1);
}
