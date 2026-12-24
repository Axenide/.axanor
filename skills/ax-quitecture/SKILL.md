---
name: ax-quitecture
description: >-
  Design, review, and incrementally refactor software with
  Domain-Driven Design (DDD), SOLID, KISS, DRY, and YAGNI.
  Use for domain modeling, bounded contexts, invariants,
  dependency direction, hexagonal or Clean Architecture,
  module boundaries, state ownership, coupling, and architectural fitness functions.
  Apply when rules drift across callers, implementations
  break a shared contract, or abstractions make changes
  harder. Skip routine edits with no design question.
---

# ax-quitecture

Make the next real change easier to get right. Start with one behavior someone
cares about. Find the rule behind it, the code that owns it, and the evidence
that would reveal a regression.

Before introducing a boundary, make a concrete case for it.

> When ___ changes, ___ must stay true. Today ___ can break it.
> Put ___ in charge and check it by ___.

Use this as a design test. If the only benefit is conformance to a pattern,
keep the simpler design. For a new system, ground the risk in a required case.

## Match the requested work

- **Review or explain.** Inspect without editing. Support each finding with a
  concrete scenario and its impact. Separate defects from preferences.
- **Design.** Start from a required use case and a rejected or exceptional case.
  Choose the smallest design that handles both. Mark assumptions about new behavior.
- **Plan.** Order changes by dependency and risk. Give each step a check and a
  safe stopping point. For a plan-only request, leave the code untouched.
- **Refactor.** Make the requested changes through small, verified steps. Keep
  features and bug fixes separately identifiable. Preserve behavior outside the
  requested change.
- **Implement a feature.** Extend the existing model where it fits. Limit
  structural work to what the feature needs.

Follow the user's scope, local conventions, and explicit constraints. Use the
available evidence and tools. If working from a snippet, bound conclusions to
that snippet. Ask only when an unresolved choice materially changes correctness,
compatibility, or the requested outcome and no safe assumption will do.

### Respect coherent architecture

Read relevant design decisions, dependency rules, and a comparable feature.
Follow the established approach when it fits the requested behavior, even if
you would choose differently for a new project. Distinguish a deliberate
constraint from a historical accident by checking callers and tests.
Depart only for an explicit goal or a demonstrated conflict. Explain why a
local change within the current design falls short and limit the migration
to the affected paths.

## Trace a behavior before proposing structure

1. Pick a concrete input or event. Trace its path from entry point through
   decisions, state changes, effects, and the result observed by a caller.
2. Trace a second path that could contradict it. Look for another writer,
   a retry, a different adapter, a rejected action, or a competing update.
3. Identify the source of each rule. Compare requirements, examples, callers,
   tests, persisted data, and implementation as available. Flag disagreements.
   Keep observed behavior distinct from intended behavior.
4. Name the cost of the current design. Point to a rule edited in several
   places, an invalid state a caller can create, a dependency that prevents a
   check, or an unrelated change that propagates.
5. Compare leaving it alone, making a local change, and introducing a boundary.
   Discard options that violate required behavior. Among the rest, prefer the
   one that reduces the demonstrated risk with the least ongoing complexity.

For a broad request, map the affected capabilities first. Prioritize correctness
and irreversible effects, then repeated change costs. Work through one complete
use case at a time. Keep track of what remains in scope.

For a new system, walk the same paths using examples. Start with one complete
interaction, including how it fails. Defer a directory hierarchy until the
decisions, data, and ownership justify it.

## Apply Domain-Driven Design at the depth the problem warrants

### Establish language and ownership

- Build a **ubiquitous language** from the words people use to describe actions,
  decisions, and outcomes. Prefer precise verbs such as `dismiss`, `expire`,
  and `replace` where a generic `update` hides different rules.
- Distinguish a **subdomain** (a part of the problem) from a **bounded context**
  (the scope in which one model and vocabulary hold). Invest most in the rules
  that differentiate the product. Keep routine storage and glue straightforward.
- Test a proposed split with a sentence that is true on one side and false on
  the other. Check whether the difference reflects meaning, lifecycle, or
  authority. Different screens or table names alone are weak evidence.
- For each interaction between contexts, identify the upstream meaning, the
  downstream need, the exchanged data, and who translates it. Preserve separate
  models where meanings conflict. Translate foreign concepts at the edge.
- Share a model only when its owners accept the same semantics and can
  coordinate changes. Keep context boundaries independent of deployment.
  A module in one process can be sufficient.

### Find the invariant and its enforcement point

Write the strongest relevant rule in domain language. Include when it must
hold and what must happen on rejection. Check a boundary value or an action
sequence that could falsify it. Do not invent a rule to justify a model.

Choose only the building blocks that answer a concrete question.

| Question | Smallest useful expression |
| --- | --- |
| Does meaning depend only on validated contents? | Use a **value object** or validated value with explicit equality, units, and construction rules where needed. |
| Does the same thing persist through changes? | Give an **entity** stable identity. Distinguish it from a snapshot or a storage row. |
| Which state must change together to preserve a rule? | Form the smallest **aggregate** that can enforce it. Route mutations through its root or equivalent operation. |
| Does a rule span values with no natural owner? | Use a named policy, pure function, or **domain service** with explicit inputs. |
| Does creation itself involve several rules? | Centralize valid construction. Add a factory only if ordinary construction obscures the decision. |
| Does the application need to load and save an aggregate as a unit? | Express those operations in domain terms. Introduce a **repository** when it hides meaningful persistence decisions. |
| Does another part react to a fact that already happened? | Name a **domain event** in the past tense. Prefer a direct call when a caller needs an immediate answer. |

Protect the rule on every relevant write path. Keep defensive checks at external
boundaries and storage constraints that protect against races. Give the rule one
authoritative meaning even when several mechanisms enforce it.

For concurrent work, test two actors starting from the same state. Identify
where the operation becomes final. For mutually exclusive outcomes, check what
prevents both writes from succeeding, such as a conditional write, constraint,
lock, or serialized owner. Check transaction isolation before relying on it.

If work crosses consistency boundaries, specify which intermediate states are
allowed, who retries, and how duplicates or failures are handled. Distinguish
an internal fact from a published contract. If delivery must survive a crash,
check the gap between saving state and sending the message. Persist the intent
atomically with the change when needed. Account for repeated delivery.

### Express the same rule in the project's paradigm

Suppose only a pending request can be withdrawn. Pick one native representation.

- In a functional design, return the next state or a rejection from
  `withdraw(state)`. Let the caller perform effects on success.
- In a procedural design, give one module control of the record and expose
  a checked operation to its callers.
- In an object model, let the request enforce the transition through its
  behavior. Avoid an unrestricted public state setter.
- In a message-driven design, let the state owner process the command. Define
  the response to a repeated command and distinguish it from a new request.

For each, check that a second withdrawal cannot repeat the effect. Avoid
adding classes, inheritance, or a messaging runtime solely to express the rule.

## Decide what belongs together

### Information hiding

Name a design decision likely to change, such as an indexing scheme, cache
policy, or provider-specific identifier. Locate every caller that must know
it. Give one module responsibility for that knowledge and expose operations
in the caller's vocabulary. Keep observable guarantees and failure modes
explicit. Test the boundary by changing the hidden choice in a concrete
example and checking which callers would still need edits.

### Cohesion, coupling, and locality of behavior

- Pick two realistic changes, one to a rule and one to a mechanism. Trace
  where each is understood, edited, and tested. Use change history as a clue
  when available. Exclude bulk formatting and mechanical renames.
- Merge or colocate pieces when understanding one decision requires piecing
  together fragments that consistently change together. Split when an
  independent change forces unrelated consumers to adapt.
- Look beyond imports. Shared mutable records, required call sequences, and
  implicit event ordering can couple modules even without direct references.
- Walk the common path from input to outcome. Keep the decision, its rejection
  cases, and the relevant state transition easy to find together. Inline
  forwarding steps that hide the decision without protecting a contract.
  Preserve a single authoritative rule across entry points. Judge locality
  by the knowledge a maintainer must reconstruct, never by a file quota.

### State ownership and lifetime

For each mutable resource affected, identify who creates it, who may write,
who can observe it, and who releases or invalidates it. Prefer derived values
over synchronized copies. Pass a snapshot when a reader needs a point-in-time
view. If freshness matters, specify how the reader obtains the current value.

Trace cancellation, reentry, and late completion where applicable. For example,
if a search for B supersedes A, complete B first and A last. Check that A
cannot overwrite B or clear its loading state. Let the owner verify the active
request before applying results when cancellation alone offers no guarantee.
Preserve intentional sharing and use the project's synchronization mechanisms.

## Use SOLID as five tests of a design

Apply the tests that matter to the change. Treat a function, module, protocol,
message handler, data transformation, or object as a possible unit of design.
Use the project's idioms for expressing contracts.

### S · Single Responsibility

Identify who requests each kind of change and why. Keep decisions that change
together close. Separate independently changing concerns when one repeatedly
disturbs the other. Check that changing a wire format leaves eligibility rules
alone. Avoid splitting a coherent operation merely because it has several steps.

### O · Open/Closed

Identify a specific dimension of variation. If adding another supported provider
requires editing the same unrelated decisions, isolate that variation behind a
function, table, or protocol. Try the required variant against the design.
For a closed set of states, keep an exhaustive branch when it makes missing
cases visible. Avoid extension systems for hypothetical variants.

### L · Liskov Substitution

Take a valid caller of the advertised contract and substitute each implementation.
Check accepted inputs, promised outcomes, invariants across calls, failure
semantics, and observable effects such as ordering or cancellation. Reject
stronger preconditions and weaker guarantees. A matching signature proves little.

If a provider cannot honor a promise, narrow the contract, expose a separate
capability, or adapt the difference honestly. Never turn unsupported operations
into apparent success. Run the same behavioral examples against each provider.

### I · Interface Segregation

List what each consumer actually uses. Look for callers forced to acquire
unrelated permissions, implement unused operations, or depend on unrelated
changes. Group operations by coherent capability. Preserve operations that
must be performed atomically. Avoid a separate interface per function by reflex.

### D · Dependency Inversion

Trace what the policy imports and what it must know to run. Let the policy
define the capability it needs in its own vocabulary. Supply the implementation
from the outside when a volatile detail would otherwise dictate policy.
Try changing the external representation without editing the decision.

Passing a framework client as an argument still exposes its contract. Passing a
value, a callable, or a small protocol may be enough. Use direct dependencies
for stable, appropriate concepts. Composition needs no container.

## Place boundaries deliberately

Use hexagonal architecture and Clean Architecture to control dependencies where
isolation pays off. Keep these roles distinct even when they fit in one file.

| Role | Responsibility |
| --- | --- |
| Inbound adapter | Decode input, validate its shape, invoke a use case, and map the result back to the caller. |
| Application operation | Coordinate access checks, loading, decisions, transactions, and effects in their required order. |
| Domain model | Decide what is allowed and compute the transition from domain facts, including any domain authorization rules. |
| Outbound adapter | Implement an external capability and translate its data, errors, and guarantees. |
| Composition point | Choose concrete implementations and connect them at the edge of the application. |

Express a **port** as the contract needed by a use case. Keep device,
transport, and persistence types out of independent rules. Follow source
dependencies as well as runtime calls. An operation may call storage at runtime
while the storage adapter depends on a contract defined by the application.

- Prefer passing a fact such as the current instant when a decision only needs
  that fact. Introduce a clock capability when the consumer must control sampling.
- Keep simple queries direct when they only project data. Retain access controls
  and reuse authoritative calculations where results depend on domain rules.
- Break a dependency cycle by locating the misplaced decision or moving
  coordination to the caller. Check that a shared module or event bus would
  actually remove the coupling before adding one.
- Treat process splits, asynchronous delivery, separate read and write models,
  and event sourcing as independent decisions. Require a concrete need and
  account for migration, operation, and failure recovery.

## Resolve competing principles

Give required behavior and explicit constraints priority. Protect domain rules
and public contracts. Then minimize the work needed to understand, verify, and
change them. Use the following checks when design principles pull apart.

| Tension | Decision test |
| --- | --- |
| KISS and correctness | Choose the simplest design that handles the hardest required case, including failure. Count state, hidden dependencies, and steps to understand a change. |
| DRY and local autonomy | Imagine a rule change. If both sites must change for the same reason, share its definition. If either can legitimately diverge, keep them independent. |
| YAGNI and extensibility | Name the variation required today or backed by a concrete constraint. Defer unused hooks. Preserve an inexpensive way to change course. |
| Composition and inheritance | Compose independent behavior. Use subtyping only where every variant keeps the full contract. |
| Isolation and performance | Preserve measured budgets and resource lifetimes. Check the relevant path before adding calls, copies, allocations, or remote round trips. |

Apply the reverse test, too. Try removing a proposed layer. If callers retain
the same guarantees and the change becomes easier to follow, omit it. Keep a
thin wrapper when it carries a real compatibility, ownership, or translation
responsibility.

## Refactor in verified increments

1. **Establish a baseline.** Identify the public surface and consumers. Run
   relevant existing checks if possible. Record pre-existing failures. Include
   observable details such as error categories, exit status, ordering, timing
   guarantees, persisted formats, and side effects when they matter.
2. **Pin behavior at a stable boundary.** Add characterization examples where
   coverage is missing. Include success, rejection, and a realistic edge case.
   Capture the observable result and effects. Avoid freezing private call order
   unless order is part of the contract. Flag suspected bugs separately.
   When callers share a rule but differ in validation or error mapping,
   characterize those differences before extracting the common decision.
3. **Choose one move.** Name a decision, separate calculation from I/O, direct
   callers through one operation, introduce an adapter, or remove an unnecessary
   abstraction. Avoid mixing unrelated renames, formatting, and migrations.
4. **Keep the system usable.** Move one path at a time. When consumers cannot
   migrate together, keep a compatible entry point and delegate to one owner.
   For stored or published formats, plan coexistence, migration, recovery, and
   the evidence needed to retire the old form.
5. **Compare after each move.** Run the same checks. Compare old and new
   outcomes on representative inputs where useful. Isolate irreversible effects
   during comparison. Never replay live writes just to compare implementations.
   On an unexpected difference, isolate the last change and resolve the cause.
6. **Finish the requested scope.** Check remaining callers and alternative write
   paths. Remove obsolete paths only when consumers have migrated. Run broader
   relevant checks, inspect the final changes, and preserve unrelated work.

Use the existing test style. Match verification to the risk.

| Risk | Check |
| --- | --- |
| Illegal state or lost transition | Try a boundary value and a sequence of actions. Inspect state after rejection. |
| Implementation mismatch | Run shared contract examples against real adapters where feasible. Include failure paths and a caller that depends on the guarantee. |
| Translation error | Exercise the public boundary with realistic data, including unknown, absent, and empty values where distinct. |
| Conflicting writes or repeated delivery | Interleave callers, retry after partial failure, and check both final state and effect count. |
| Hidden coupling | Walk a concrete change through both designs. Name the edits, dependencies, or invalid states eliminated and any new cost. |

When execution is unavailable, provide the specific input, expected observation,
and check still needed. Label static conclusions and unverified behavior clearly.

## Keep architectural guarantees verifiable

Use an architectural fitness function when a recurring risk has a stable,
observable failure condition. Prefer an existing test, dependency check, or
measurement that runs with the project's normal checks.

1. State the guarantee, the scope, and a concrete violation. For example, a
   provider adapter may depend on the scheduling policy, but the policy must
   remain usable without any provider SDK.
2. Choose a check that observes that guarantee. For the example, build or
   load the policy in isolation without provider packages. If the requirement
   also forbids transitive dependencies, inspect the resolved dependency graph.
3. Confirm that the current valid case passes and an isolated violating example
   fails for the expected reason. Discard the deliberate violation. Report
   untested assumptions if the environment cannot run the check.
4. For existing violations, record the affected edges and prevent new ones
   within scope. Shrink that baseline as violations disappear. Document the
   reason and removal condition for exceptions.

Avoid checks that freeze layout or arbitrary counts. If a check would cost
more than the failure it prevents, keep a concrete review example instead.

## Calibrate with examples

Use the rules in these examples only within their stated scenarios.

### One playlist, two occurrences of the same track

Suppose a playlist allows duplicates. A user moves the second occurrence of
track A to the front. A library identifies a track by recording, while a
playlist must distinguish each occurrence.

- Trace `[A₁, B, A₂]` to `[A₂, A₁, B]`. A test comparing track counts alone
  would miss a move of the wrong entry.
- Keep track identity for library metadata. Reuse an occurrence key if one
  exists. If the public command supplies only a track ID, surface the ambiguity
  before changing its meaning. Preserve established callers.
- Put the reorder rule in one operation over the ordered entries. Check that
  each occurrence remains exactly once and unaffected entries retain their
  relative order. Keep a provider's positional encoding in its adapter.

### One rule, two entry points

Suppose interactive and scheduled runs must reject a job at or after its
deadline. Both paths read time and decide eligibility independently.

- Extract a decision such as `canStart(job, instant)` in the existing module.
  Keep time acquisition and launching with the caller. Preserve the defined
  sampling point and time precision.
- Check just before, exactly at, and just after the deadline through both paths.
  Verify that rejection causes no launch. If the old paths disagree, identify
  the behavior change explicitly before treating it as a refactor.
- Stop once both callers use the same decision. Add coordination only if a
  separate requirement, such as exclusive execution, demands it.

### Similar code, independent reasons to change

Suppose a notification preview and a log viewer both truncate text to 80
characters. One follows a display preference and the other an export contract.
Keep the limits local. A wider preview must leave exported logs unchanged.
Share a low-level text operation only if its semantics really coincide.

## Review the result and hand it back

- Can a caller still bypass the important rule? What shows that it holds?
- Can each implementation fulfill the actual consumer's contract?
- Who owns each changed state transition, including late or failed work?
- Which architectural guarantee needs a regression check, if any?
- What concrete change is easier now? What complexity did the solution add?
- Did the work preserve every required observable behavior and stay in scope?

Answer in the user's language and requested format. For a review, rank findings
by impact and cite concrete locations when available. If no material issue is
supported, say so and identify any meaningful coverage gap. For a design, give
the decision, an example, and the trade-off. For implementation, summarize what
changed, what was checked, and what remains uncertain. Keep the report
proportional to the work. Omit empty sections and pattern inventories.
