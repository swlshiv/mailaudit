# An amend after a refused commit can rewrite a commit of main

**What.** A hook that refuses a shell call also drops the `git commit` in it. A later `git commit --amend` then rewrites the branch's old tip, which can be a merge of main, and `git push` publishes it under the new message. Lane `native-composer-inputs` pushed 850c8a41 (composer input-rules pin) this way, a rewrite of 7b93a1bc (the merge of [PR 475](https://github.com/swlshiv/mailaudit/pull/475), checks on merge queue groups). The gap closes when a guard refuses an amend of a commit that is on `origin/main`. That guard lives in swlshiv/claude-settings.

**Status:** open.

**Decision:** none.
