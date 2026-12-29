---
name: <short kebab-case feature slug>
description: <one-line summary — this is what bash hey frontmatter:show matches on for duplicate/relation checks>
---

# {Feature Name}

> Every section below is filled or written as exactly `None`. Never explain an empty section with prose.

## Description
What the feature is and why it exists, in plain language.

## Specification
BDD-like language. A `**Scenario (Golden):**` for each thing the feature must do, with its `**Scenario (Edge):**` scenarios (honest malfunctions and misuse — what the user gets wrong, what the outside world returns) and `**Scenario (Adversarial):**` scenarios (malicious intent — what an attacker tries, what must be refused) directly beneath it. Behavioural cases only. A Golden with no Edges beneath it is unfinished, and so is one that untrusted input can reach with no Adversarials.

## Constraining Rules
Filenames only, one per line, of what applies to this feature (RULES.md, STANDARDS.md, DESIGN.md, company policies present in the system). No descriptions. `None` if nothing applies.

## Related Project Decisions
Filenames only, one per line, of existing decisions (.hey/Decisions/) that shape how this feature must work. No descriptions. `None` if nothing applies.

## Feature-Specific Decisions
Consequential choices scoped to this feature alone — an approach or tradeoff that constrains implementation — not general enough to be a standalone Decision. Never restate what the Specification scenarios already define: branches, error paths, and validation rules are not decisions. `None` if there are none.

## Data Model
What it needs and touches in persisted data: entities, attributes, relations. `None` if it touches none.

## File Map
`None` until implemented. Then three lists:
- **Owns:** directories the feature introduced, code and tests. No single files unless outside of owning directories.
- **Touches:** `filepath@method` in other features' code this feature changed.
- **Used by:** `filepath@method` outside Owns that use this feature's code.

## Technicalities
Technical details, dependencies, code examples, usage, etc, to technically understand or use this feature across the project. Only relevant details or caveats, the code is normally its own documentation. `None` if there are none.

## Related Features
Filenames only, one per line, of other features this one overlaps, depends on, or is commonly discussed alongside. No descriptions. `None` if there are none.

## Implementation Plan
`None` until drafted. Then the three parts below, kept current while the feature is built, and removed once every item is done.

### Steps
The steps in order, with the decisions taken, the features affected, and what is out of scope.

### Scenarios
One line per scenario of the Specification, in the order to build them: `- [ ] <scenario> · <test file> · <todo | red | green>`. Scenarios covered by the same tests and code share a line. One that no test can cover names its manual check in place of the test file, and is `green` once that check is done. Tick a line when it's `green`.

### Definition of Done (DoD)
Tick an item only when its result is in, and write that result after it (`→ <command>: <what it came to>`).
- [ ] The change is reviewed, with nothing left open
- [ ] Every older test that changed is listed, with the reason
- [ ] The linter and static checks pass
- [ ] The full test suite passes on the final code
- [ ] The File Map is filled here, and `Used by` updated in the features whose code this one uses
- [ ] Related Features point both ways
- [ ] Related decisions are updated or documented, and `bash hey decisions:check` passes
- [ ] `DATAMODEL.md` and `SCHEMA.md` match the data model, if it changed
- [ ] The project's docs that describe the changed behavior are updated
