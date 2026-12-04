#!/bin/bash
# Lists the commits since the last upload that changed the cards' data: the
# database and the scheduler. Since ADR 0030 those merge without waiting for
# Lucas, and they reach his cards only through an upload, so `make upload`
# runs this once the build is up, before it tags the build's commit
# `v<version>-<build>`.
#
# scripts/data-changes.sh [<commit>]: compares with <commit>, by default the
# last upload's, the nearest v* tag behind HEAD.

set -euo pipefail
# git reads a pathspec from the folder it runs in, and those below are from
# the repo's root.
cd "$(git rev-parse --show-toplevel)"

# What reaches the cards' data, as git pathspecs from the repo's root, each
# with what it holds. One per line, so two branches that each add one change
# different lines: that layout is our own.
data_paths=(
  # The database schema and its migrations, which all live in FichaData/Schema*.
  'Packages/FichaKit/Sources/FichaData/Schema*'
  # The one way in to the cards that show up, those in Lucas's reviews, and
  # which cards take an answer.
  'Packages/FichaKit/Sources/FichaData/CardsInReviews.swift'
  # The scheduler, which spaces each review with FSRS, says where a card
  # stands: in Lucas's reviews, flagged, waiting in its deck to be fixed, set
  # aside on its own, or set aside by its decks, every one of them, since a
  # folder sets nothing aside (ADR 0052), and keeps the cards in his reviews
  # for the planners to pick from.
  'Packages/FichaKit/Sources/FichaCore/Scheduler/'
  # Which decks a deck sat inside, as tags inside tags are named (ADR 0021,
  # ADR 0024), which the scheduler no longer reads since folders (ADR 0052),
  # but the migration that brought folders does, to carry what a deck took
  # from the decks it sat inside, such as being set aside or chosen to sync,
  # to each deck.
  'Packages/FichaKit/Sources/FichaCore/TagsInsideTags.swift'
  # Which cards review now brings, when the review panel shows up on its own
  # and with which cards, the settings' defaults, and the trigger's names,
  # which the review log stores.
  'Packages/FichaKit/Sources/FichaCore/ReviewNow.swift'
  'Packages/FichaKit/Sources/FichaCore/AppearancePlanner.swift'
  'Packages/FichaKit/Sources/FichaCore/ReviewSettings.swift'
  'Packages/FichaKit/Sources/FichaCore/Trigger.swift'
  # FSRS's arithmetic, which spaces every card, and its build (ADR 0026): our
  # crate, whole, with the version of fsrs-rs its lock pins, and the Swift that
  # wraps it for FichaCore.
  'Packages/FichaKit/Rust/'
  'Packages/FichaKit/Sources/FichaFSRS/'
)

since=${1:-$(git describe --tags --abbrev=0 --match 'v*' HEAD 2>/dev/null || true)}
if [[ -z $since ]]; then
  # Before the first tagged upload, the commit that added this script, since
  # which those changes merge without Lucas.
  since=$(git log --diff-filter=A --format=%h -- scripts/data-changes.sh | tail -n 1)
  if [[ -z $since ]]; then
    echo "Nothing to compare with: no upload carries a v* tag, and this script isn't committed yet."
    exit 0
  fi
  echo "No upload carries a v* tag yet, so this compares with $since, the commit that added this list, since which those changes merge without Lucas."
fi
changes=$(git log --format='  %h %s' "$since..HEAD" -- "${data_paths[@]}")
if [[ -z $changes ]]; then
  echo "Since $since, nothing changed the cards' database or scheduler."
else
  echo "Since $since, these changed the cards' database or scheduler. They reach Lucas's cards once he installs this build, so he looks at them first:"
  echo "$changes"
fi
