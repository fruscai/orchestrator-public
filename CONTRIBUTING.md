# Contributing to Orchestrator

Use temporary project directories for routing tests. When changing how a question is answered, check both the selected question and the next unanswered one. Share a fictional example rather than a real routing log.

From the repository root, run the following check in a POSIX shell.

```sh
python3 -B -m unittest discover -s tests
```

## What to include in a change

Test two open questions in different temporary projects. Confirm that answering one leaves the other untouched. Include the project selection rule in the test name.

Include the revision you tested and the first failing step. See [setup and troubleshooting](README.md) and [security guidance](SECURITY.md).
