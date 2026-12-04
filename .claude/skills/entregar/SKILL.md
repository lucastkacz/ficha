---
name: entregar
description: Deja lo construido conforme a obra, con la decisión, sus issues, el pliego y el plano al día; la retro, solo si algo se torció.
disable-model-invocation: true
model: opus
effort: medium
---

# Entregar

The user typed `/entregar` once a node's PR merged, or with the PR to deliver. Leave everything as built, and look back only if something went sideways. Read [`../../method/method.md`](../../method/method.md) first, then the pliego. With no pliego, tell the user `/preparar` comes first, and stop.

## 1. As built

The PR is the one the user names, or this session's last merged one. Read it with its commits, its issues and every comment.

- **Each issue it closed**: where what was built differs from what the issue asked, such as a criterion dropped or a choice made while building, a comment on the issue says what and why. What's left undone becomes an issue in its area, written as [`../../method/method.md`](../../method/method.md) says.
- **The decision**: its artifact marks each piece built, linked to the PR, published again as [`../../method/artifacts.md`](../../method/artifacts.md) says.
- **The pliego and the plano**: they match the code as merged. What still differs goes in a PR of its own, through the three checks.
- **A PR that changes a command's or an agent type's model or effort**: what the first command run after its merge, often this one, ran with, where its machine shows it, such as a cloud session's model and effort, for step 4's line. It also tells whether the command's model took: in plan mode, in auto mode or under model restrictions, the session may keep its own.

Done when every issue the PR closed, and its decision, tell what was built, and a PR that changed a model or an effort has what the first command after it ran with.

## 2. Clean up

Do what the pliego says follows a merge, such as removing the merged branch's folders.

When the PR changed what the user sees and the pliego names a try of each build before it's published, offer the try in one line: with the user's OK, on the machine the pliego's Where it runs names, the session brings the default branch up to date where the pliego says and runs the try there, and the publishing waits until the user says the try was good. From a node's branch, before its merge, the try runs only when the user asks.

Done when each of those steps ran, or the user has the one that needs them, and a PR that changed what the user sees has its try offered.

## 3. A retro, only if something went sideways

What went sideways, as [`../../method/method.md`](../../method/method.md) says: what the PR's body lists, and what its comments and commits show since it opened. For each: what happened, why, and the change to the method, the pliego or the project's tools that would have avoided it, as a Task issue in the area of the way of working; a procedure that couldn't run on its machine already has its Task, from `/construir`'s step 4. With nothing sideways, no retro.

Done when each thing that went sideways has its Task issue, or nothing did.

## 4. Tell the user

One line: what was delivered, by the decision's title, linked; what the first command after it ran with, when step 1 found it; what's left, by the issues' titles, linked; and the next step, which after a probe is `/decision` for the piece it held back. The same line, in the repo's language and starting with `Delivered:`, goes on the merged PR as a comment, which tells a later `/recorrida` the PR was delivered.

Done when the user has the line, and the PR has it as a comment.
