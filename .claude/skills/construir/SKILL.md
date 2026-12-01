---
name: construir
description: Construye un nodo: sus issues listos en una rama corta, con sus tests primero, revisados, en un solo PR.
disable-model-invocation: true
model: opus
effort: medium
---

# Construir

The user typed `/construir` with a node, such as `Mac › UI › Settings`, or an issue, whose node it builds. Build the node's ready issues on one branch, their tests first, check them, and open the node's PR. Read [`../../method/method.md`](../../method/method.md) first, then the pliego, its plano and the project's standards. With no pliego, tell the user `/preparar` comes first, and stop.

## 1. The node's issues

The open issues of type Feature, Bug or Task whose area is the node or below it, leaving out those assigned to the user and those an open PR already closes, found as the project's instructions say: tell the user which PR holds each, and who opened it when someone other than the user did. Read each with every comment. A bug named alone, because it blocks everything, is a node of its own.

Done when you have the list. With nothing ready, tell the user what the node holds, such as Ideas waiting for `/debate` or issues an open PR holds, and stop.

## 2. Replanteo

Set each issue against today's code: the files and tests it touches, and anything it assumes that changed since it was decided, such as a part renamed, a rule moved or a decision replaced. An acceptance criterion that doesn't name its proof gets one, in the issue, as [`../../method/method.md`](../../method/method.md)'s Issues says.

- **Something changed**: stop, and ask the user in one message, with how it was and how it is.
- **The plano must change**: a change order, as [`../../method/artifacts.md`](../../method/artifacts.md) shows one. Stop until the user approves it; a big one goes back to `/debate`.

A node that adds or changes a screen with steps gets a table, kept for step 4's check 2: a row for each step in each state the product can launch in that the code can see, such as the first device or another one, with what the step shows and how the user leaves it. Where the pliego names a way to draw a proposal before the code, each row is played there. A row with no way out, or a step that shows nothing, is a question for the user, in one message, before the tests first.

A step of the node that needs the user or their machine, such as their OK to run something there, is asked for as soon as it shows, here or later in the build or the checks, and the work goes on while the answer comes. When its turn comes, it runs at once if the user has said yes, and waits only while they haven't answered; on a no, or when its machine can't be reached, it gets done another way, such as the user taking it by hand.

Done when each issue has its files and tests, every criterion its proof, nothing it assumes has changed, a screen with steps its table, each row played where the pliego can draw it and each question on it answered, and each step the replanteo showed that needs the user has been asked for.

## 3. Build

Open the node's branch from the default branch, as [`../../method/method.md`](../../method/method.md) names it, or as the project's instructions say. Each run of the tests goes where the pliego says; where that's CI on a draft PR, the first push opens the node's PR as a draft. This command's model and effort, in its frontmatter, hold for the turn the user typed it in alone: when its later turns, such as one a wake-up or the user's reply starts, would run at a session's model or effort other than these, ask the user once, in a line, to set the session to them, and go on either way. Where the tests run on another machine, before each push the session searches the tests for the values and the behavior its commits change, such as a default, an order or a name, updates those tests in the commit that changes them, and checks that each file it changed imports what it uses. Before the node's first push, look again as step 1 does: when an open PR now closes one of the node's issues, stop, and tell the user which PR holds which issue, as step 1 does. Then the node in two rounds:

1. **The tests first**: for each issue in turn, a test that fails for its reason, the bug reproduced or an `Accept (test)` criterion unmet, marked with its issue as the project's standards say, in a commit that names the issue. A test for an `Accept (test)` criterion reaches the subject the criterion names, such as a command or a build target, not only a part it calls; where no test can run that subject, it reaches the nearest way that fails when the subject is wrong, such as reading what the subject would run. An `Accept (review)` criterion gets no test: step 4's check 2 reads it. What a test needs that doesn't exist yet gets a stub that compiles and fails it, so one missing part doesn't hide the other tests. Run them all at once, and see each fail for its own issue's reason.
2. **The code**: for each issue in turn, each building on the last, in a commit that names the issue, never side by side from the same head: issues built so meet at a join, whose conflicts and regressions cost rounds; a change order the user approved updates the plano in it. Then run the project's tests until all pass, each fix in a commit of its own that names its issue. Each commit of this round, a fix's too, also updates the lines elsewhere that describe what it changed: the project's standards say which changes those are and how to find the lines. The words searched for them, such as each name the change removes or renames, and the hits left on purpose, each with why, are kept for the PR's body, and go in the draft's as soon as there is one.

A fix that would change a decision goes back to `/debate`: stop, and tell the user.

Done when every issue has its commits, and each bug and `Accept (test)` criterion its passing test.

## 4. The three checks

Checks 2 and 3 start once step 3 is done. Each reads the node's whole diff once, in one pass, not each issue as it lands; how a check runs again after fixes is below them.

1. **Tests and CI**: every command the pliego names, passing.
2. **What each issue asked for**: a fresh reviewer gets the issues, with their comments, step 2's table of a screen's steps, if any, and the diff, and reports for each issue whether `Qué buscamos` and every acceptance criterion hold, and for each row of the table whether the code shows the step and leaves it as the row says, citing file and line. It also lists each way the diff's code branches on an input, such as what opened a window, a setting or a state, with the test that reaches it: a branch no test reaches is a finding.
3. **The plano and the standards**: a fresh reviewer gets the plano, the standards and the diff, and reports each rule broken, citing the rule, the file and the line. It also gets the words searched for stale lines and the hits left on purpose (step 3): it searches the words again, adds those the change implies that the list lacks, judges each hit left, and reports the list it ran, which then stands as step 3's. It also gets the checks by hand the node leaves, which step 5 adds where the pliego keeps checks by hand: one the diff needs that the list lacks, or one a test or a picture could take instead, is a finding. A diff too large for one careful read, such as files moved in from outside the repo, is split by groups of files, a fresh reviewer each, all in the same pass, and the check passes when every group does. The groups together are one pass over the whole diff: their findings are fixed together, and the check runs again as after any other pass.

A change the user sees gets its pictures, as the pliego says. Fix every finding, and before committing a fix, read it against the rule its finding cites and, for the text it writes, the project's standards for documents. A finding on an algorithm, such as an order, a merge or a schedule, is fixed with a test of the rule the algorithm keeps over generated cases, seeded so a failure reproduces, in the project's tests, before the check runs again. A finding of a stale line is fixed by searching the repo for its word, and for what the change it contradicts implies, fixing each hit, or sending it apart as the next line says, or listing it as left on purpose, and adding the words to step 3's list, before the check runs again; a finding on an error path, the same way, reaches every throw of its kind in the function it changes. A fix, for a finding or of a line step 3's search found, that touches only a path the pliego lists under what waits for the user's OK, when the node's own change touches none, goes apart, so the node's PR still merges itself: to a Task in that path's area, written as [`../../method/method.md`](../../method/method.md) says, or to a small PR of its own, with the project's label for it, that the user merges; the node's PR names it. Then run the check it came from again: once a pass has read the whole diff, a review run again reads the lines the fixes changed and what they could leave stale. Then a procedure the node writes for agents that its issues didn't ask for, such as steps to take on another machine, runs once as written, on the machine it's for: its turn comes after its last change, before the PR is ready, and, when it needs the user, it goes then as step 2 says. When it can't run there, the node gets that step done another way, as step 2 says, and the procedure goes to a Task of its own, in the area of the way of working, written as [`../../method/method.md`](../../method/method.md) says.

Done when all three pass with no finding left, each step that needs the user ran or got done another way, and each such procedure ran as written, or its step got done another way and the procedure has its own Task.

## 5. The PR

With no draft yet, the node's first push comes now: look again first, as step 3 says. Then one PR from the node's branch, or the draft its rounds ran on, in the repo's language: a title that names the node and what it does, then each issue it closes (`Closes #<n>`), what was built, the three checks' results, the words searched for stale lines and the hits left on purpose (step 3), each fix sent apart, with its Task or PR (step 4), the pictures, the link to each check by hand the node leaves, for a probe what it found, how each procedure of step 4 ran, or how the node got its step done instead, with the procedure's Task, and what went sideways while building, as [`../../method/method.md`](../../method/method.md) says, or that nothing did. A PR that opens now opens as a draft when the node leaves checks by hand, since each names its PR. Each check by hand the node leaves, the list check 3 read, is then added where the pliego keeps checks by hand and linked from the body, and only then is the PR marked ready.

- **It changes a path the pliego lists under what waits for the user's OK**: the project's label for it, and the user's merge command, last in the message.
- **Otherwise**: it merges itself once CI passes, as the project's instructions turn that on, or, where they say GitHub can't, the user's merge command, last in the message.

Tell the user in one line: the PR, linked, and whether it merges itself or waits for them. After the merge, `/entregar`.

Done when each check by hand the node leaves is where the pliego keeps them, linked from the body, and then the PR is ready, merging itself or labeled for the user's merge, and the user has the line.
