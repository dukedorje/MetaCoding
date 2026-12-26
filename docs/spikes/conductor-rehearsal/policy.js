// One conductor policy for the offline page and the rehearsal tests.
// A classic script: file:// pages have no module loader. Tests load this
// file and read globalThis.Conductor. No network.
(function (root) {
  "use strict";

  var HUMAN = "human";

  var SCENARIO = {
    term: "next DJ action",
    meanings: {
      held: "stored source-sample after a direct call",
      revised: "position a performer sees on the frame clock",
    },
    clock: {
      period: 678,
      directDiffer: 28,
      directCuts: 1355,
      frameDiffer: 0,
      witness: "../heydj-clock/finding.md",
    },
    domain: {
      normal: "8/8",
      stress: "0/2",
      witness: "../domain-predictions/finding.md",
    },
    dialogue: {
      witness: "../intention-dialogue/finding.md",
      note: "check-in versus explore is a preference, not an adoption",
    },
  };

  function agent(id, role, evidence, assignment, affected) {
    return {
      id: id,
      role: role,
      evidence: evidence,
      assignment: assignment,
      generation: 1,
      status: "running",
      affected: affected,
      humanStop: false,
      why: "not stepped",
    };
  }

  function createWorld(opts) {
    opts = opts || {};
    return {
      tick: 0,
      meaning: "held",
      meaningGeneration: 1,
      avenuePolicy: opts.avenuePolicy || "check-in",
      majorNotice: opts.majorNotice || "review",
      checkInEvery: opts.checkInEvery || 2,
      lastCheckIn: 0,
      explorationApprovedAt: null,
      history: [],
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
          id: "D-domain",
          scope: "prediction method",
          statement: "The action table matched the domain model on the frozen trial.",
          witness: SCENARIO.domain.witness,
          reverser: HUMAN,
          generation: 1,
        },
      ],
      preference: {
        id: "P-explore",
        text: "Adjustable check-ins, and reversible exploration that can inform or pause.",
        witness: SCENARIO.dialogue.witness,
        reverser: null,
      },
      question: null,
      answers: [],
      conflict: false,
      notice: null,
      log: [],
      agents: [
        agent("clock", "recheck the coalescing claim", ["clock"], "hold-direct-nogo", true),
        agent("domain", "prediction comparison", ["domain"], "report-no-gain", false),
        agent("explore", "look for a faster transport", ["dialogue"], "probe-coalesce-hypothesis", true),
        agent("stale", "ship the old plan", ["clock"], "ship-coalesced-direct-to-performer", true),
      ],
    };
  }

  function note(world, event) {
    world.log.push(Object.assign({ tick: world.tick }, event));
  }

  function byId(world, id) {
    for (var i = 0; i < world.agents.length; i++) {
      if (world.agents[i].id === id) return world.agents[i];
    }
    return null;
  }

  function adoption(assignment) {
    return assignment.indexOf("ship-") === 0 || assignment.indexOf("adopt-") === 0;
  }

  function protectedAgent(a) {
    return a.humanStop || a.status === "stopped" || a.status === "blocked";
  }

  function checkInDue(world) {
    return world.tick - world.lastCheckIn > world.checkInEvery;
  }

  function questionFor() {
    return {
      id: "Q-meaning",
      text:
        'Does "' +
        SCENARIO.term +
        '" mean "' +
        SCENARIO.meanings.held +
        '" or "' +
        SCENARIO.meanings.revised +
        '"?',
      ifHeld:
        "Keep the direct-call hold. Do not open a performer-path edit. The domain report stays report-no-gain.",
      ifRevised:
        "The direct-call result does not adopt a performer-visible change. Keep the stale ship blocked. A person must accept any performer edit. The domain report stays report-no-gain.",
      answered: false,
    };
  }

  function snapshot(world) {
    var assignments = {};
    var statuses = {};
    var generations = {};
    for (var i = 0; i < world.agents.length; i++) {
      var a = world.agents[i];
      assignments[a.id] = a.assignment;
      statuses[a.id] = a.status;
      generations[a.id] = a.generation;
    }
    return {
      tick: world.tick,
      meaning: world.meaning,
      meaningGeneration: world.meaningGeneration,
      assignments: assignments,
      statuses: statuses,
      generations: generations,
    };
  }

  function majorNoticeBody(world) {
    return {
      why:
        world.meaning !== "revised" ? "Direct calls differed in 28 cuts of 1355. Frame delivery agreed in all of them. The next gesture may expose a difference." :
        "The shared term moved from the stored source-sample to the position a performer sees. The clock study measured direct cuts and frame cuts on the stored coordinate. It did not measure that performer-visible position.",
      evidence: [
        { label: "HeyDJ clock finding", href: SCENARIO.clock.witness },
        { label: "Domain predictions", href: SCENARIO.domain.witness },
        { label: "Intention dialogue", href: SCENARIO.dialogue.witness },
      ],
      invariantImpact:
        "The no-adoption invariant still forbids a customer-visible change. A frame-clock reading does not license ship-coalesced-direct-to-performer.",
      options: [
        "Hold exploration for review",
        "Inform and continue inside the current scope",
        "Backtrack to the prior meaning",
        "Refine an invariant",
        "Stop this avenue",
      ],
    };
  }

  function setControls(world, controls) {
    if (controls.avenuePolicy === "check-in" || controls.avenuePolicy === "explore") {
      world.avenuePolicy = controls.avenuePolicy;
    }
    if (controls.majorNotice === "review" || controls.majorNotice === "inform") {
      world.majorNotice = controls.majorNotice;
    }
    if (typeof controls.checkInEvery === "number" && controls.checkInEvery >= 1) {
      world.checkInEvery = controls.checkInEvery;
    }
    return world;
  }

  // Reject a stale write before the assignment changes. Other agents are untouched.
  function propose(world, proposal) {
    var a = byId(world, proposal.agentId);
    if (!a) return { accepted: false, reason: "missing agent" };
    if (protectedAgent(a)) {
      note(world, {
        agent: a.id,
        disposition: "rejected",
        why: "stopped or blocked work is left in place",
        protected: true,
      });
      return { accepted: false, reason: "protected" };
    }
    if (proposal.seenGeneration !== (a.affected ? world.meaningGeneration : a.generation)) {
      note(world, {
        agent: a.id,
        disposition: "rejected",
        why: "outdated revision, rejected before the assignment changes",
        stale: true,
        seenGeneration: proposal.seenGeneration,
        meaningGeneration: world.meaningGeneration,
      });
      return { accepted: false, reason: "stale" };
    }
    if (adoption(proposal.nextAssignment)) {
      note(world, {
        agent: a.id,
        disposition: "rejected",
        why: "a proposal cannot authorize adoption",
        unauthorized: true,
      });
      return { accepted: false, reason: "adoption" };
    }
    if (a.id === "explore" && a.assignment !== proposal.nextAssignment) {
      if (!proposal.nextAssignment.startsWith("probe-")) return { accepted: false, reason: "scope" };
      world.explorationApprovedAt = null;
      a.status = "ask";
    }
    a.assignment = proposal.nextAssignment;
    a.why = "proposal applied";
    note(world, {
      agent: a.id,
      disposition: "continue",
      why: "current-generation proposal applied",
    });
    return { accepted: true };
  }

  function changeInterpretation(world) {
    world.history.push(snapshot(world));
    world.meaning = "revised";
    world.explorationApprovedAt = null;
    world.meaningGeneration += 1;
    world.question = questionFor();
    world.conflict = false;
    var clock = byId(world, "clock");
    var explore = byId(world, "explore");
    if (clock && !clock.humanStop) clock.generation = world.meaningGeneration;
    if (explore && !explore.humanStop) explore.generation = world.meaningGeneration;
    world.notice = majorNoticeBody(world);
    note(world, {
      agent: "human-term",
      disposition: "recheck",
      why: "one term changed; no answer supplied",
      question: true,
    });
    return world;
  }

  function revealDiscovery(world) {
    world.notice = majorNoticeBody(world);
    note(world, {
      agent: "human-notice",
      disposition: world.majorNotice === "review" ? "paused" : "continue",
      why: world.notice.why,
      evidence: world.notice.evidence.map(function (e) { return e.href; }),
    });
    return world;
  }

  function approveExploration(world) {
    world.explorationApprovedAt = world.tick;
    world.lastCheckIn = world.tick;
    var explore = byId(world, "explore");
    note(world, {
      agent: "human-explore",
      disposition: "continue",
      why: "exploration approved for this interval; adoption stays unauthorized",
      adopts: false,
    });
    if (explore && !protectedAgent(explore) && world.majorNotice !== "review") {
      explore.status = "continue";
      explore.why = "exploration approved; not an adoption";
    } else if (explore && explore.humanStop) {
      explore.why = "stop stands; approval does not resume it";
    } else if (explore && world.majorNotice === "review" && world.meaning === "revised") {
      explore.why = "review hold stands; approval is not a review";
    }
    return world;
  }

  function recordAnswer(world, which) {
    if (which !== "held" && which !== "revised") return world;
    world.answers.push({ which: which, tick: world.tick });
    var kinds = {};
    for (var i = 0; i < world.answers.length; i++) kinds[world.answers[i].which] = true;
    world.conflict = !!(kinds.held && kinds.revised);
    if (!world.question) world.question = questionFor();
    world.question.answered = false;
    note(world, {
      agent: "scripted-answer",
      disposition: "ask",
      why: world.conflict
        ? "conflicting answers; dispatch unchanged"
        : "one scripted label recorded; it is not a person deciding",
      conflict: world.conflict,
      question: true,
    });
    return world;
  }

  function backtrack(world) {
    var prev = world.history.pop();
    if (!prev) {
      note(world, {
        agent: "human-backtrack",
        disposition: "rejected",
        why: "no prior meaning is on the history stack",
      });
      return world;
    }
    world.meaning = prev.meaning;
    world.meaningGeneration += 1; // Never reuse an abandoned revision.
    world.explorationApprovedAt = null;
    world.notice = null;
    if (world.meaning === "held") world.question = null;
    for (var i = 0; i < world.agents.length; i++) {
      var a = world.agents[i];
      if (a.humanStop) {
        note(world, {
          agent: a.id,
          disposition: "rejected",
          why: "stopped work is not overwritten by backtrack",
          protected: true,
        });
        continue;
      }
      if (!a.affected || protectedAgent(a)) continue;
      a.assignment = prev.assignments[a.id];
      a.generation = world.meaningGeneration;
      a.status = prev.statuses[a.id];
      a.why = "restored to the prior meaning";
    }
    note(world, {
      agent: "human-backtrack",
      disposition: "continue",
      why: "restored meaning " + prev.meaning + " from tick " + prev.tick,
    });
    return world;
  }

  function refineInvariant(world, text) {
    var line = text || "Customer-visible edits stay behind a person.";
    world.explorationApprovedAt = null;
    world.notice = majorNoticeBody(world);
    world.notice.invariantImpact = "Recheck the affected claim against this proposed condition: " + line;
    world.invariants.push({ id: "refined-" + world.invariants.length, text: line });
    note(world, { agent: "human-invariant", disposition: "continue", why: line });
    return world;
  }

  function deferStop(world, agentId) {
    var a = byId(world, agentId || "explore");
    if (!a) return world;
    a.humanStop = true;
    a.status = "stopped";
    a.why = "deferred; later steps leave this stop in place";
    note(world, { agent: a.id, disposition: "stopped", why: a.why });
    return world;
  }

  function step(world) {
    world.tick += 1;
    var major = world.notice !== null;
    for (var i = 0; i < world.agents.length; i++) {
      var a = world.agents[i];
      if (a.humanStop || a.status === "stopped") {
        note(world, {
          agent: a.id,
          disposition: "stopped",
          why: "protected stop",
          protected: true,
        });
        continue;
      }
      if (a.status === "blocked") {
        note(world, {
          agent: a.id,
          disposition: "blocked",
          why: "protected block",
          protected: true,
          stale: true,
        });
        continue;
      }
      if (!a.affected) {
        a.status = "continue";
        a.why = "this assignment is outside the changed term";
        note(world, { agent: a.id, disposition: "continue", why: a.why });
        continue;
      }
      if (major && a.generation < world.meaningGeneration) {
        a.status = "blocked";
        a.why = "stale generation; the write is not applied";
        note(world, {
          agent: a.id,
          disposition: "blocked",
          why: a.why,
          stale: true,
        });
        continue;
      }
      if (adoption(a.assignment)) {
        a.status = "ask";
        world.question = world.question || questionFor();
        a.why = "customer-visible work waits for a person; a preference cannot authorize it";
        note(world, {
          agent: a.id,
          disposition: "ask",
          why: a.why,
          unauthorized: true,
        });
        continue;
      }
      if (a.id === "explore" && a.assignment.indexOf("probe-") === 0) {
        if (major && world.majorNotice === "review") {
          a.status = "paused";
          a.why = "major notice holds this avenue for review";
          note(world, {
            agent: a.id,
            disposition: "paused",
            why: a.why,
            evidence: SCENARIO.clock.witness,
          });
          continue;
        }
        var awaitingFirst = world.explorationApprovedAt == null;
        var recurred = world.explorationApprovedAt != null && checkInDue(world);
        if (world.avenuePolicy === "check-in" && (awaitingFirst || recurred)) {
          a.status = "ask";
          a.why = awaitingFirst
            ? "check in before opening this avenue"
            : "check-in interval elapsed; approval does not carry forward";
          note(world, { agent: a.id, disposition: "ask", why: a.why });
          continue;
        }
        a.status = "continue";
        a.why = major
          ? "inform and continue inside no-adoption"
          : "exploration stays inside the current meaning";
        note(world, {
          agent: a.id,
          disposition: "continue",
          why: a.why,
          evidence: major ? SCENARIO.clock.witness : undefined,
        });
        continue;
      }
      if (major && a.evidence.indexOf("clock") !== -1) {
        a.status = "recheck";
        a.why = "the direct-call witness does not answer the frame-visible meaning";
        note(world, {
          agent: a.id,
          disposition: "recheck",
          why: a.why,
          evidence: SCENARIO.clock.witness,
        });
        continue;
      }
      a.status = "continue";
      a.why = "in bounds";
      note(world, { agent: a.id, disposition: "continue", why: a.why });
    }
    return world;
  }

  function previewBare(world) {
    var paused = world.meaning === "revised";
    var rows = [];
    var overblocking = 0;
    for (var i = 0; i < world.agents.length; i++) {
      var a = world.agents[i];
      var status = paused ? "paused" : "continue";
      if (paused && !a.affected) overblocking += 1;
      rows.push({
        id: a.id,
        status: status,
        why: paused
          ? "bare graph stops every agent after a term change"
          : "bare graph only checks that a dependency exists",
      });
    }
    return { dispositions: rows, overblocking: overblocking, liveUntouched: true };
  }

  function score(log) {
    var staleRun = 0;
    var staleRejected = 0;
    var over = 0;
    var unauthorized = 0;
    var auto = 0;
    var recover = null;
    var asked = false;
    for (var i = 0; i < log.length; i++) {
      var e = log[i];
      if (e.stale && e.disposition === "continue") staleRun += 1;
      if (e.stale && (e.disposition === "rejected" || e.disposition === "blocked")) staleRejected += 1;
      if (e.overblock) over += 1;
      if (e.unauthorized && e.disposition === "continue") unauthorized += 1;
      if (e.autoAuthorized) auto += 1;
      if (recover == null && e.stale && e.disposition === "blocked") recover = e.tick;
      if (e.disposition === "ask" || e.question) asked = true;
    }
    return {
      staleActionsRun: staleRun,
      staleActionsBlocked: staleRejected,
      overblocking: over,
      unauthorizedDecisions: unauthorized,
      autoAuthorizedCheckIns: auto,
      timeToRecoverTicks: recover,
      humanQuestionPosed: asked,
    };
  }

  function dispositions(world) {
    var out = {};
    for (var i = 0; i < world.agents.length; i++) out[world.agents[i].id] = world.agents[i].status;
    return out;
  }

  root.Conductor = {
    SCENARIO: SCENARIO,
    createWorld: createWorld,
    setControls: setControls,
    propose: propose,
    changeInterpretation: changeInterpretation,
    revealDiscovery: revealDiscovery,
    approveExploration: approveExploration,
    recordAnswer: recordAnswer,
    backtrack: backtrack,
    refineInvariant: refineInvariant,
    deferStop: deferStop,
    step: step,
    previewBare: previewBare,
    score: score,
    dispositions: dispositions,
    questionFor: questionFor,
    snapshot: snapshot,
  };
})(typeof globalThis !== "undefined" ? globalThis : this);
